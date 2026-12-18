import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../constants.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'checkout_screen.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<AppState>().cart;
    final total = cart.fold(0, (sum, l) => sum + l.total);
    final inStock = cart.every((l) => l.kg <= l.product.stock);
    return Scaffold(
      appBar: AppBar(),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BigTitle('Миний сагс'),
          Expanded(
            child: cart.isEmpty
                ? const EmptyView(
                    Icons.shopping_bag_outlined,
                    'Таны сагс хоосон байна.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: cart.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 14),
                    itemBuilder: (_, i) => _CartItem(cart[i]),
                  ),
          ),
          if (cart.isNotEmpty)
            SafeArea(
              minimum: const EdgeInsets.all(16),
              child: Column(
                children: [
                  InfoRow('Нийт:', formatMoney(total), bold: true),
                  const SizedBox(height: 8),
                  SubmitButton(
                    'Захиалах',
                    inStock
                        ? () async {
                            push(context, CheckoutScreen(cart, fromCart: true));
                          }
                        : null,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CartItem extends StatelessWidget {
  const _CartItem(this.line);
  final CartLine line;

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    final product = line.product;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: SectionTitle(product.name)),
              IconButton(
                tooltip: 'Сагснаас хасах',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => guard(
                  context,
                  () => app.run(
                    (repo, user) => repo.removeFromCart(user, product.id),
                  ),
                ),
              ),
            ],
          ),
          Text(
            '${formatMoney(product.price)}/кг · ${product.sellerName}',
            style: const TextStyle(color: AppColors.gray),
          ),
          if (line.kg > product.stock)
            Text(
              'Үлдэгдэл ${formatKg(product.stock)}. Жингээ багасгана уу.',
              style: const TextStyle(color: AppColors.red),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              KgStepper(
                kg: line.kg,
                max: product.stock,
                onChanged: (kg) => guard(
                  context,
                  () => app.run(
                    (repo, user) => repo.setCartKg(
                      user,
                      product,
                      // Үлдэгдлээс хэтэрсэн бол шууд үлдэгдэлд тааруулна.
                      kg > product.stock && product.stock >= kgStep
                          ? product.stock
                          : kg,
                    ),
                  ),
                ),
              ),
              const Spacer(),
              Text(
                formatMoney(line.total),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ],
      ),
    );
  }
}
