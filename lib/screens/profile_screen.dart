import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'addresses_screen.dart';
import 'checkout_screen.dart';
import 'orders_screen.dart';
import 'reviews_screen.dart';
import 'seller_screens.dart';
import 'settings_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    if (!await confirm(context, 'Системээс гарах уу?')) return;
    if (!context.mounted) return;
    await guard(context, context.read<AppState>().logout);
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AppState>().user!;
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        children: [
          const BigTitle('Миний бүртгэл'),
          ListTile(
            leading: const CircleAvatar(
              radius: 28,
              backgroundColor: AppColors.line,
              child: Icon(Icons.person, size: 36, color: AppColors.gray),
            ),
            title: SectionTitle(user.name),
            subtitle: Text(user.email),
          ),
          const SizedBox(height: 16),
          Loader<(int, int, int)>(
            load: (repo, user) async => (
              (await repo.orders(user, OrderScope.buyer)).length,
              (await repo.addresses(user.id)).length,
              (await repo.reviews(userId: user.id)).length,
            ),
            builder: (context, counts) {
              final (orders, addresses, reviews) = counts;
              return Column(
                children: [
                  _MenuRow(
                    'Миний захиалгууд',
                    'Нийт $orders захиалга',
                    () => push(context, const OrdersScreen()),
                  ),
                  _MenuRow(
                    'Хүргэлтийн хаягууд',
                    'Нийт $addresses хаяг',
                    () => push(context, const AddressesScreen()),
                  ),
                  _MenuRow(
                    'Төлбөрийн мэдээлэл',
                    user.payMethod,
                    () => push(context, const PaymentScreen()),
                  ),
                  _MenuRow(
                    'Миний үнэлгээнүүд',
                    'Нийт $reviews үнэлгээ',
                    () => push(context, const MyReviewsScreen()),
                  ),
                  switch (user.sellerStatus) {
                    SellerStatus.approved => _MenuRow(
                      'Миний дэлгүүр',
                      'Зар болон ирсэн захиалга',
                      () => push(context, const SellerScreen()),
                    ),
                    SellerStatus.pending => const _MenuRow(
                      'Худалдагч болох',
                      'Хүсэлтийг админ хянаж байна',
                      null,
                    ),
                    SellerStatus.rejected => _MenuRow(
                      'Худалдагч болох',
                      'Хүсэлт цуцлагдсан. Дахин илгээх боломжтой',
                      () => showSellerRequest(context),
                    ),
                    SellerStatus.none => _MenuRow(
                      'Худалдагч болох',
                      'Мах зарах хүсэлт илгээх',
                      () => showSellerRequest(context),
                    ),
                  },
                  _MenuRow(
                    'Тохиргоо',
                    'Нууц үг, мэдэгдэл',
                    () => push(context, const SettingsScreen()),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => _logout(context),
            child: const Text('Системээс гарах'),
          ),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow(this.title, this.subtitle, this.onTap);
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ListTile(
        title: SectionTitle(title),
        subtitle: Text(
          subtitle,
          style: const TextStyle(fontSize: 12, color: AppColors.gray),
        ),
        trailing: onTap == null ? null : const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
      const Divider(height: 1, color: AppColors.line),
    ],
  );
}

class PaymentScreen extends StatelessWidget {
  const PaymentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Төлбөрийн мэдээлэл')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionTitle('Үндсэн төлбөрийн хэрэгсэл'),
          const SizedBox(height: 12),
          PayMethodPicker(
            selected: app.user!.payMethod,
            onChanged: (method) => guard(
              context,
              () => app.run((repo, user) => repo.setPayMethod(user, method)),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Захиалга хийхэд энэ хэрэгсэл автоматаар сонгогдоно. '
            'Картын мэдээллийг аппликейшн дотор хадгалахгүй.',
            style: TextStyle(color: AppColors.gray),
          ),
        ],
      ),
    );
  }
}
