import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'orders_screen.dart';
import 'reviews_screen.dart';
import 'seller_screens.dart';
import 'settings_screen.dart';

class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 4,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Админ'),
        actions: [
          IconButton(
            tooltip: 'Тохиргоо',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => push(context, const SettingsScreen()),
          ),
          IconButton(
            tooltip: 'Системээс гарах',
            icon: const Icon(Icons.logout),
            onPressed: () => guard(context, context.read<AppState>().logout),
          ),
        ],
        bottom: const TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.center,
          tabs: [
            Tab(text: 'Хүсэлт'),
            Tab(text: 'Зар'),
            Tab(text: 'Сэтгэгдэл'),
            Tab(text: 'Захиалга'),
          ],
        ),
      ),
      body: TabBarView(
        children: [
          _list<User>(
            load: (repo, user) => repo.sellerRequests(user),
            empty: 'Шинэ хүсэлт алга байна.',
            item: _SellerRequestCard.new,
          ),
          _list<Product>(
            load: (repo, _) => repo.products(),
            empty: 'Зар алга байна.',
            item: ProductAdminCard.new,
          ),
          _list<Review>(
            load: (repo, _) => repo.reviews(),
            empty: 'Сэтгэгдэл алга байна.',
            item: (review) => ReviewCard(
              review,
              title: '${review.userName} – ${review.productName}',
              onDelete: () => deleteReview(context, review),
            ),
          ),
          const OrderList(OrderScope.all),
        ],
      ),
    ),
  );

  Widget _list<T>({
    required Future<List<T>> Function(Repository, User) load,
    required String empty,
    required Widget Function(T) item,
  }) => Loader<List<T>>(
    load: load,
    builder: (context, items) => items.isEmpty
        ? EmptyView(Icons.inbox_outlined, empty)
        : ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (_, i) => item(items[i]),
          ),
  );
}

class _SellerRequestCard extends StatelessWidget {
  const _SellerRequestCard(this.applicant);
  final User applicant;

  Future<void> _decide(BuildContext context, bool approve) => guard(
    context,
    () => context.read<AppState>().run(
      (repo, admin) => repo.decideSeller(admin, applicant.id, approve: approve),
    ),
    success: approve ? 'Хүсэлтийг баталлаа.' : 'Хүсэлтийг цуцаллаа.',
  );

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(applicant.name),
        Text(applicant.email, style: const TextStyle(color: AppColors.gray)),
        Text('${applicant.sellerLocation} · ${applicant.sellerPhone}'),
        const SizedBox(height: 12),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: SubmitButton('Батлах', () => _decide(context, true)),
            ),
            Expanded(
              child: SubmitButton(
                'Цуцлах',
                () => _decide(context, false),
                dark: true,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
