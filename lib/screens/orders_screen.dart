import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../constants.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'reviews_screen.dart';

enum OrderTab {
  approved('Батлагдсан', {OrderStatus.approved, OrderStatus.delivered}),
  pending('Хүлээгдэж буй', {OrderStatus.pending}),
  cancelled('Цуцлагдсан', {OrderStatus.cancelled});

  const OrderTab(this.label, this.statuses);
  final String label;
  final Set<OrderStatus> statuses;
}

class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key, this.initialTab = OrderTab.approved});
  final OrderTab initialTab;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BigTitle('Захиалгууд'),
        Expanded(child: OrderList(OrderScope.buyer, initialTab: initialTab)),
      ],
    ),
  );
}

/// Төлөвөөр ангилсан захиалгын жагсаалт (худалдан авагч, худалдагч, админ).
class OrderList extends StatefulWidget {
  const OrderList(this.scope, {super.key, this.initialTab = OrderTab.pending});
  final OrderScope scope;
  final OrderTab initialTab;

  @override
  State<OrderList> createState() => _OrderListState();
}

class _OrderListState extends State<OrderList> {
  late OrderTab _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          spacing: 8,
          children: [
            for (final tab in OrderTab.values)
              ChoiceChip(
                label: Text(tab.label),
                selected: tab == _tab,
                showCheckmark: false,
                shape: const StadiumBorder(),
                side: BorderSide.none,
                backgroundColor: Colors.transparent,
                selectedColor: AppColors.dark,
                labelStyle: TextStyle(
                  color: tab == _tab ? Colors.white : AppColors.dark,
                ),
                onSelected: (_) => setState(() => _tab = tab),
              ),
          ],
        ),
      ),
      Expanded(
        child: Loader<List<Order>>(
          load: (repo, user) => repo.orders(user, widget.scope),
          builder: (context, all) {
            final orders = all
                .where((o) => _tab.statuses.contains(o.status))
                .toList();
            if (orders.isEmpty) {
              return const EmptyView(
                Icons.receipt_long_outlined,
                'Захиалга алга байна.',
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: orders.length,
              separatorBuilder: (_, _) => const SizedBox(height: 16),
              itemBuilder: (_, i) => _OrderCard(orders[i], widget.scope),
            );
          },
        ),
      ),
    ],
  );
}

Color _statusColor(OrderStatus status) => switch (status) {
  OrderStatus.pending => AppColors.orange,
  OrderStatus.approved || OrderStatus.delivered => AppColors.green,
  OrderStatus.cancelled => AppColors.red,
};

class _StatusText extends StatelessWidget {
  const _StatusText(this.status);
  final OrderStatus status;

  @override
  Widget build(BuildContext context) => Text(
    status.label,
    style: TextStyle(color: _statusColor(status), fontWeight: FontWeight.w600),
  );
}

class _OrderCard extends StatelessWidget {
  const _OrderCard(this.order, this.scope);
  final Order order;
  final OrderScope scope;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: SectionTitle('Захиалга №${order.number}')),
            Text(
              formatDate(order.createdAt),
              style: const TextStyle(color: AppColors.gray),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(order.items.map((i) => i.name).join(', ')),
        Text(
          [
            if (scope != OrderScope.buyer) 'Авагч: ${order.buyerName}',
            if (scope != OrderScope.seller) 'Худалдагч: ${order.sellerName}',
          ].join(' · '),
          style: const TextStyle(color: AppColors.gray),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Жин: ${formatKg(order.totalKg)}'),
            Text(
              formatMoney(order.total),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            OutlinedButton(
              onPressed: () => push(context, OrderDetailScreen(order.id)),
              child: const Text('Дэлгэрэнгүй'),
            ),
            _StatusText(order.status),
          ],
        ),
      ],
    ),
  );
}

class OrderDetailScreen extends StatelessWidget {
  const OrderDetailScreen(this.orderId, {super.key});
  final int orderId;

  Future<void> _setStatus(
    BuildContext context,
    Order order,
    OrderStatus status,
  ) async {
    if (status == OrderStatus.cancelled &&
        !await confirm(context, 'Энэ захиалгыг цуцлах уу?')) {
      return;
    }
    if (!context.mounted) return;
    await guard(
      context,
      () => context.read<AppState>().run(
        (repo, user) => repo.setOrderStatus(user, order, status),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Хүргэлтийн мэдээлэл')),
    body: Loader<Order?>(
      load: (repo, user) => repo.order(user, orderId),
      builder: (context, order) {
        if (order == null) {
          return const EmptyView(Icons.search_off, 'Захиалга олдсонгүй.');
        }
        final userId = context.read<AppState>().user!.id;
        final isSeller = order.sellerId == userId;
        final canReview =
            order.buyerId == userId && order.status == OrderStatus.delivered;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(child: SectionTitle('Хүргэлт #${order.number}')),
                _StatusText(order.status),
              ],
            ),
            Text(
              formatDate(order.createdAt),
              style: const TextStyle(color: AppColors.gray),
            ),
            const SizedBox(height: 24),
            const SectionTitle('Захиалсан мах'),
            const SizedBox(height: 8),
            for (final item in order.items) ...[
              InfoRow(
                '${item.name}\n${formatKg(item.kg)} × ${formatMoney(item.price)}',
                formatMoney(item.total),
              ),
              if (canReview)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () =>
                        push(context, ReviewsScreen(item.productId)),
                    child: const Text('Үнэлгээ өгөх'),
                  ),
                ),
            ],
            const Divider(height: 32, color: AppColors.line),
            const SectionTitle('Захиалгын мэдээлэл'),
            const SizedBox(height: 8),
            InfoRow('Худалдан авагч:', order.buyerName),
            InfoRow('Худалдагч:', order.sellerName),
            InfoRow('Хүргэлтийн хаяг:', order.address),
            InfoRow('Төлбөрийн хэрэгсэл:', order.payMethod),
            InfoRow('Захиалгын дүн:', formatMoney(order.subtotal)),
            InfoRow('Хүргэлтийн төлбөр:', formatMoney(order.fee)),
            InfoRow('Нийт үнэ:', formatMoney(order.total), bold: true),
            const SizedBox(height: 24),
            if (isSeller) ...[
              if (order.status == OrderStatus.pending)
                SubmitButton(
                  'Батлах',
                  () => _setStatus(context, order, OrderStatus.approved),
                ),
              if (order.status == OrderStatus.approved)
                SubmitButton(
                  'Хүргэгдсэн болгох',
                  () => _setStatus(context, order, OrderStatus.delivered),
                ),
              if (order.status == OrderStatus.pending ||
                  order.status == OrderStatus.approved) ...[
                const SizedBox(height: 12),
                SubmitButton(
                  'Цуцлах',
                  () => _setStatus(context, order, OrderStatus.cancelled),
                  dark: true,
                ),
              ],
            ],
          ],
        );
      },
    ),
  );
}
