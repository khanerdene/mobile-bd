import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../constants.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'cart_screen.dart';
import 'product_screen.dart';
import 'profile_screen.dart';

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key});

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  String _search = '';
  String? _type;
  ProductSort _sort = ProductSort.newest;
  bool _grid = false;
  bool _searching = false;

  Future<void> _pickType() async {
    // '' = бүх төрөл; null = цонхыг хаасан.
    final type = await _pick('Махны төрөл', {
      '': 'Бүгд',
      for (final e in meatTypes.entries) e.key: '${e.value}  ${e.key}',
    }, _type ?? '');
    if (type != null) setState(() => _type = type.isEmpty ? null : type);
  }

  Future<void> _pickSort() async {
    final sort = await _pick('Эрэмбэлэх', {
      for (final s in ProductSort.values) s: s.label,
    }, _sort);
    if (sort != null) setState(() => _sort = sort);
  }

  Future<T?> _pick<T>(String title, Map<T, String> options, T current) =>
      showFormSheet<T>(
        context,
        Column(
          children: [
            SectionTitle(title),
            for (final MapEntry(:key, :value) in options.entries)
              ListTile(
                title: Text(value),
                trailing: key == current
                    ? const Icon(Icons.check, color: AppColors.red)
                    : null,
                onTap: () => Navigator.pop(context, key),
              ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final cartCount = context.watch<AppState>().cart.length;
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: _searching
            ? TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Махны нэрээр хайх',
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _search = v),
              )
            : null,
        actions: [
          IconButton(
            tooltip: _searching ? 'Хайлтыг хаах' : 'Хайх',
            icon: Icon(_searching ? Icons.close : Icons.search),
            onPressed: () => setState(() {
              _searching = !_searching;
              _search = '';
            }),
          ),
          IconButton(
            tooltip: 'Сагс',
            icon: Badge(
              isLabelVisible: cartCount > 0,
              label: Text('$cartCount'),
              child: const Icon(Icons.shopping_bag_outlined),
            ),
            onPressed: () => push(context, const CartScreen()),
          ),
          IconButton(
            tooltip: 'Миний бүртгэл',
            icon: const CircleAvatar(
              radius: 14,
              backgroundColor: AppColors.line,
              child: Icon(Icons.person, size: 20, color: AppColors.gray),
            ),
            onPressed: () => push(context, const ProfileScreen()),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BigTitle('Жагсаалт'),
          const Divider(height: 1, color: AppColors.line),
          Row(
            children: [
              Expanded(
                child: _FilterButton(
                  Icons.filter_list,
                  _type ?? 'Шүүлтүүр',
                  _pickType,
                ),
              ),
              Expanded(
                child: _FilterButton(Icons.swap_vert, _sort.label, _pickSort),
              ),
              IconButton(
                tooltip: _grid ? 'Жагсаалтаар' : 'Тороор',
                icon: Icon(_grid ? Icons.view_list : Icons.grid_view_sharp),
                onPressed: () => setState(() => _grid = !_grid),
              ),
            ],
          ),
          Expanded(
            child: Loader<List<Product>>(
              query: (_search, _type, _sort),
              load: (repo, _) =>
                  repo.products(search: _search, type: _type, sort: _sort),
              builder: (context, products) => products.isEmpty
                  ? const EmptyView(Icons.search_off, 'Мах олдсонгүй.')
                  : _grid
                  ? GridView.builder(
                      padding: const EdgeInsets.all(16),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 14,
                            crossAxisSpacing: 14,
                            mainAxisExtent: 240,
                          ),
                      itemCount: products.length,
                      itemBuilder: (_, i) => _ProductCard(products[i], true),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: products.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 14),
                      itemBuilder: (_, i) => _ProductCard(products[i], false),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton(this.icon, this.label, this.onPressed);
  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    style: TextButton.styleFrom(foregroundColor: AppColors.dark),
    onPressed: onPressed,
    icon: Icon(icon, size: 20),
    label: Text(label, overflow: TextOverflow.ellipsis),
  );
}

class _ProductCard extends StatelessWidget {
  const _ProductCard(this.product, this.grid);
  final Product product;
  final bool grid;

  @override
  Widget build(BuildContext context) {
    final info = Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            product.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          Text(
            product.location,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: AppColors.gray),
          ),
          const SizedBox(height: 4),
          Stars(product.rating, count: product.reviewCount),
          const SizedBox(height: 6),
          Text(
            product.stock < kgStep
                ? 'Дууссан'
                : '${formatMoney(product.price)} / кг',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
    return AppCard(
      padding: EdgeInsets.zero,
      onTap: () => push(context, ProductScreen(product.id)),
      child: grid
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: ProductImage(product)),
                info,
              ],
            )
          : IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: 110, child: _FillImage(product)),
                  Expanded(child: info),
                ],
              ),
            ),
    );
  }
}

/// Мөрийн өндрийг зураг биш, текст тодорхойлно.
class _FillImage extends StatelessWidget {
  const _FillImage(this.product);
  final Product product;

  @override
  Widget build(BuildContext context) =>
      Stack(children: [Positioned.fill(child: ProductImage(product))]);
}
