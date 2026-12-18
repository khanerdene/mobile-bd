import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../constants.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Нэг махны бүх үнэлгээ.
class ReviewsScreen extends StatelessWidget {
  const ReviewsScreen(this.productId, {super.key});
  final int productId;

  @override
  Widget build(BuildContext context) => Loader<(List<Review>, bool)>(
    load: (repo, user) async => (
      await repo.reviews(productId: productId),
      await repo.canReview(user, productId),
    ),
    builder: (context, data) {
      final (reviews, canReview) = data;
      final userId = context.read<AppState>().user!.id;
      final mine = reviews.where((r) => r.userId == userId).firstOrNull;
      return Scaffold(
        appBar: AppBar(title: const Text('Үнэлгээ, сэтгэгдэл')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              '${reviews.length} үнэлгээ',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            for (final review in reviews) ...[
              ReviewCard(review, title: review.userName),
              const SizedBox(height: 12),
            ],
          ],
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.all(16),
          child: canReview
              ? SubmitButton(
                  mine == null ? 'Үнэлгээ өгөх' : 'Үнэлгээгээ засах',
                  () => showReviewSheet(context, productId, mine),
                )
              : const Text(
                  'Захиалга тань хүргэгдсэний дараа үнэлгээ өгөх боломжтой.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.gray),
                ),
        ),
      );
    },
  );
}

/// Миний өгсөн үнэлгээнүүд.
class MyReviewsScreen extends StatelessWidget {
  const MyReviewsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Миний үнэлгээнүүд')),
    body: Loader<List<Review>>(
      load: (repo, user) => repo.reviews(userId: user.id),
      builder: (context, reviews) => reviews.isEmpty
          ? const EmptyView(Icons.star_border, 'Та үнэлгээ өгөөгүй байна.')
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: reviews.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) => ReviewCard(
                reviews[i],
                title: reviews[i].productName,
                onEdit: () =>
                    showReviewSheet(context, reviews[i].productId, reviews[i]),
                onDelete: () => deleteReview(context, reviews[i]),
              ),
            ),
    ),
  );
}

Future<void> deleteReview(BuildContext context, Review review) async {
  if (!await confirm(context, 'Энэ үнэлгээг устгах уу?')) return;
  if (!context.mounted) return;
  await guard(
    context,
    () => context.read<AppState>().run(
      (repo, user) => repo.deleteReview(user, review.id),
    ),
  );
}

class ReviewCard extends StatelessWidget {
  const ReviewCard(
    this.review, {
    super.key,
    required this.title,
    this.onEdit,
    this.onDelete,
  });

  final Review review;
  final String title;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: SectionTitle(title)),
            Text(
              formatDate(review.createdAt),
              style: const TextStyle(fontSize: 12, color: AppColors.gray),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Stars(review.rating.toDouble(), size: 16),
        if (review.comment.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(review.comment),
        ],
        if (onEdit != null || onDelete != null)
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (onEdit != null)
                TextButton(onPressed: onEdit, child: const Text('Засах')),
              if (onDelete != null)
                TextButton(onPressed: onDelete, child: const Text('Устгах')),
            ],
          ),
      ],
    ),
  );
}

Future<void> showReviewSheet(
  BuildContext context,
  int productId,
  Review? existing,
) => showFormSheet(context, _ReviewForm(productId, existing));

class _ReviewForm extends StatefulWidget {
  const _ReviewForm(this.productId, this.existing);
  final int productId;
  final Review? existing;

  @override
  State<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<_ReviewForm> {
  late int _rating = widget.existing?.rating ?? 0;
  late final _comment = TextEditingController(text: widget.existing?.comment);

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final saved = await guard(
      context,
      () => context.read<AppState>().run(
        (repo, user) =>
            repo.saveReview(user, widget.productId, _rating, _comment.text),
      ),
    );
    if (saved && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const SectionTitle('Үнэлгээ өгөх'),
      const SizedBox(height: 8),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 1; i <= 5; i++)
            IconButton(
              tooltip: '$i од',
              iconSize: 40,
              onPressed: () => setState(() => _rating = i),
              icon: Icon(
                i <= _rating ? Icons.star : Icons.star_border,
                color: i <= _rating ? AppColors.star : AppColors.gray,
              ),
            ),
        ],
      ),
      const SizedBox(height: 20),
      const SectionTitle('Сэтгэгдэл бичих'),
      const SizedBox(height: 12),
      TextField(
        controller: _comment,
        maxLines: 5,
        maxLength: 500,
        decoration: const InputDecoration(hintText: 'Таны сэтгэгдэл'),
      ),
      const SizedBox(height: 16),
      SubmitButton('Үнэлгээ өгөх', _rating == 0 ? null : _submit),
    ],
  );
}
