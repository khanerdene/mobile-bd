import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../constants.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'checkout_screen.dart';
import 'reviews_screen.dart';

class ProductScreen extends StatefulWidget {
  const ProductScreen(this.productId, {super.key});
  final String productId;

  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  double _kg = 1;

  Future<void> _share(Product p) async {
    await Clipboard.setData(
      ClipboardData(
        text:
            '${p.name} – ${formatMoney(p.price)}/кг, ${p.location}\n'
            'makhmarket://product/${p.id}',
      ),
    );
    if (mounted) showMessage(context, 'Холбоосыг хууллаа.');
  }

  @override
  Widget build(BuildContext context) => Loader<Product?>(
    load: (repo, _) => repo.product(widget.productId),
    builder: (context, product) => product == null
        ? Scaffold(
            appBar: AppBar(),
            body: const EmptyView(Icons.search_off, 'Энэ зар устсан байна.'),
          )
        : _content(context, product),
  );

  Widget _content(BuildContext context, Product product) {
    final app = context.watch<AppState>();
    final isOwn = product.sellerId == app.user!.id;
    final available = product.stock >= kgStep;
    // Үлдэгдэл сонгосон жингээс бага болсон бол багасгана.
    final kg = _kg <= product.stock ? _kg : kgStep;

    return Scaffold(
      appBar: AppBar(
        title: Text(product.name),
        actions: [
          IconButton(
            tooltip: 'Хуваалцах',
            icon: const Icon(Icons.share),
            onPressed: () => _share(product),
          ),
        ],
      ),
      body: ListView(
        children: [
          SizedBox(height: 260, child: ProductImage(product, emojiSize: 120)),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        product.name,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '${formatMoney(product.price)}/кг',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                Text(
                  product.location,
                  style: const TextStyle(color: AppColors.gray),
                ),
                const SizedBox(height: 4),
                Stars(product.rating, count: product.reviewCount, size: 18),
                const SizedBox(height: 12),
                Text(product.description, style: const TextStyle(height: 1.4)),
                const SizedBox(height: 20),
                if (isOwn)
                  const Text(
                    'Энэ бол таны зар.',
                    style: TextStyle(color: AppColors.gray),
                  )
                else if (!available)
                  const Text(
                    'Энэ мах дууссан байна.',
                    style: TextStyle(color: AppColors.red),
                  )
                else ...[
                  Row(
                    children: [
                      const Expanded(child: SectionTitle('Жин')),
                      KgStepper(
                        kg: kg,
                        max: product.stock,
                        onChanged: (v) => setState(() => _kg = v),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final preset in const [1.0, 5.0, 10.0, 20.0])
                        if (preset <= product.stock)
                          ChoiceChip(
                            label: Text(formatKg(preset)),
                            selected: kg == preset,
                            onSelected: (_) => setState(() => _kg = preset),
                          ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  InfoRow(
                    'Дүн:',
                    formatMoney(CartLine(product, kg).total),
                    bold: true,
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.line),
          ExpansionTile(
            title: const Text('Дэлгэрэнгүй мэдээлэл'),
            shape: const Border(),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            children: [
              InfoRow('Худалдагч:', '${product.sellerName} (баталгаажсан)'),
              InfoRow('Төрөл:', product.type),
              InfoRow('Гарал:', product.location),
              InfoRow('Үлдэгдэл:', formatKg(product.stock)),
            ],
          ),
          const Divider(height: 1, color: AppColors.line),
          ListTile(
            title: Text('Үнэлгээ, сэтгэгдэл (${product.reviewCount})'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => push(context, ReviewsScreen(product.id)),
          ),
        ],
      ),
      bottomNavigationBar: isOwn || !available
          ? null
          : Material(
              color: Colors.white,
              elevation: 8,
              child: SafeArea(
                minimum: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: SubmitButton(
                        'Сагсанд хийх',
                        () => guard(
                          context,
                          () => app.run(
                            (repo, user) => repo.addToCart(user, product, kg),
                          ),
                          success: 'Сагсанд нэмлээ.',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SubmitButton('Худалдан авах', () async {
                        push(
                          context,
                          CheckoutScreen([
                            CartLine(product, kg),
                          ], fromCart: false),
                        );
                      }, dark: true),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
