import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../constants.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'addresses_screen.dart';
import 'orders_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen(this.lines, {super.key, required this.fromCart});

  final List<CartLine> lines;

  /// Сагснаас ирсэн бол захиалсны дараа сагсыг хоослоно.
  final bool fromCart;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  String? _addressId;
  late String _payMethod = context.read<AppState>().user!.payMethod;

  Future<void> _submit(Address address) async {
    final app = context.read<AppState>();
    final placed = await guard(
      context,
      () => app.run(
        (repo, user) => repo.placeOrder(
          user,
          widget.lines,
          address,
          _payMethod,
          clearCart: widget.fromCart,
        ),
      ),
    );
    if (!placed || !mounted) return;
    final navigator = Navigator.of(context);
    navigator.popUntil((route) => route.isFirst);
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => const OrdersScreen(initialTab: OrderTab.pending),
      ),
    );
    showMessage(context, 'Захиалга амжилттай үүслээ.');
  }

  @override
  Widget build(BuildContext context) {
    final lines = widget.lines;
    final subtotal = lines.fold(0, (sum, l) => sum + l.total);
    final sellers = lines.map((l) => l.product.sellerId).toSet().length;
    final fee = deliveryFee * sellers;

    return Scaffold(
      appBar: AppBar(title: const Text('Тооцоо')),
      body: Loader<List<Address>>(
        load: (repo, user) => repo.addresses(user.id),
        builder: (context, addresses) {
          final address =
              addresses.where((a) => a.id == _addressId).firstOrNull ??
              addresses.firstOrNull;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const SectionTitle('Хүргэлтийн хаяг'),
              const SizedBox(height: 12),
              AppCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        address?.text ?? 'Хүргэлтийн хаягаа нэмнэ үү.',
                        style: const TextStyle(height: 1.5),
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        final picked = await push<Address>(
                          context,
                          const AddressesScreen(selecting: true),
                        );
                        if (picked != null) {
                          setState(() => _addressId = picked.id);
                        }
                      },
                      child: Text(address == null ? 'Нэмэх' : 'Өөрчлөх'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              const SectionTitle('Төлбөрийн хэрэгсэл'),
              const SizedBox(height: 12),
              PayMethodPicker(
                selected: _payMethod,
                onChanged: (m) => setState(() => _payMethod = m),
              ),
              const SizedBox(height: 8),
              const Text(
                'Туршилтын хувилбар: төлбөр бодитоор төлөгдөхгүй.',
                style: TextStyle(fontSize: 12, color: AppColors.gray),
              ),
              const SizedBox(height: 28),
              const SectionTitle('Захиалга'),
              for (final line in lines)
                InfoRow(
                  '${line.product.name}, ${formatKg(line.kg)}',
                  formatMoney(line.total),
                ),
              const Divider(color: AppColors.line),
              InfoRow('Захиалга:', formatMoney(subtotal)),
              InfoRow(
                sellers > 1 ? 'Хүргэлт ($sellers худалдагч):' : 'Хүргэлт:',
                formatMoney(fee),
              ),
              InfoRow('Нийт:', formatMoney(subtotal + fee), bold: true),
              const SizedBox(height: 16),
              SubmitButton(
                'Захиалга хийх',
                address == null ? null : () => _submit(address),
              ),
            ],
          );
        },
      ),
    );
  }
}

class PayMethodPicker extends StatelessWidget {
  const PayMethodPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 12,
    children: [
      for (final method in payMethods)
        Expanded(
          child: Semantics(
            selected: method == selected,
            button: true,
            child: Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: BorderSide(
                  color: method == selected ? AppColors.red : AppColors.line,
                  width: method == selected ? 2 : 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onChanged(method),
                child: SizedBox(
                  height: 64,
                  child: Center(
                    child: Text(
                      method,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
