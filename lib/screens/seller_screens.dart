import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../constants.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'orders_screen.dart';

/// Firestore-ийн нэг баримт 1MB-аас хэтрэхгүй тул зургийг жижиг байлгана.
const _maxImageBytes = 700 * 1024;

Future<void> showSellerRequest(BuildContext context) =>
    showFormSheet<void>(context, const _SellerRequestForm());

class _SellerRequestForm extends StatefulWidget {
  const _SellerRequestForm();

  @override
  State<_SellerRequestForm> createState() => _SellerRequestFormState();
}

class _SellerRequestFormState extends State<_SellerRequestForm> {
  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();
  String? _location;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final sent = await guard(
      context,
      () => context.read<AppState>().run(
        (repo, user) => repo.requestSeller(user, _location!, _phone.text),
      ),
    );
    if (sent && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: Column(
      spacing: 12,
      children: [
        const SectionTitle('Худалдагч болох хүсэлт'),
        const Text(
          'Админ баталгаажуулсны дараа та мах зарах зар тавих эрхтэй болно.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.gray),
        ),
        LocationField(onChanged: (v) => _location = v),
        TextFormField(
          controller: _phone,
          decoration: const InputDecoration(labelText: 'Утас'),
          keyboardType: TextInputType.phone,
          validator: validatePhone,
        ),
        SubmitButton('Хүсэлт илгээх', _submit),
      ],
    ),
  );
}

class SellerScreen extends StatelessWidget {
  const SellerScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Миний дэлгүүр'),
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Зарууд'),
            Tab(text: 'Ирсэн захиалга'),
          ],
        ),
      ),
      body: const TabBarView(
        children: [_SellerProducts(), OrderList(OrderScope.seller)],
      ),
    ),
  );
}

class _SellerProducts extends StatelessWidget {
  const _SellerProducts();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: Loader<List<Product>>(
          load: (repo, user) => repo.products(sellerId: user.id),
          builder: (context, products) => products.isEmpty
              ? const EmptyView(Icons.sell_outlined, 'Та зар нэмээгүй байна.')
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: products.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) => ProductAdminCard(
                    products[i],
                    onEdit: () =>
                        push(context, ProductFormScreen(product: products[i])),
                  ),
                ),
        ),
      ),
      SafeArea(
        minimum: const EdgeInsets.all(16),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () => push(context, const ProductFormScreen()),
            child: const Text('Зар нэмэх'),
          ),
        ),
      ),
    ],
  );
}

/// Засах, устгах товчтой зарын карт (худалдагч, админ).
class ProductAdminCard extends StatelessWidget {
  const ProductAdminCard(this.product, {super.key, this.onEdit});
  final Product product;
  final VoidCallback? onEdit;

  Future<void> _delete(BuildContext context) async {
    if (!await confirm(context, '"${product.name}" зарыг устгах уу?')) return;
    if (!context.mounted) return;
    await guard(
      context,
      () => context.read<AppState>().run(
        (repo, _) => repo.deleteProduct(product.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(12),
    child: Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox.square(
            dimension: 64,
            child: ProductImage(product, emojiSize: 32),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionTitle(product.name),
              Text('${formatMoney(product.price)}/кг'),
              Text(
                '${product.sellerName} · Үлдэгдэл ${formatKg(product.stock)}',
                style: const TextStyle(fontSize: 12, color: AppColors.gray),
              ),
            ],
          ),
        ),
        if (onEdit != null)
          IconButton(
            tooltip: 'Засах',
            icon: const Icon(Icons.edit_outlined),
            onPressed: onEdit,
          ),
        IconButton(
          tooltip: 'Устгах',
          icon: const Icon(Icons.delete_outline),
          onPressed: () => _delete(context),
        ),
      ],
    ),
  );
}

class ProductFormScreen extends StatefulWidget {
  const ProductFormScreen({super.key, this.product});
  final Product? product;

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.product?.name);
  late final _price = TextEditingController(
    text: widget.product?.price.toString(),
  );
  late final _stock = TextEditingController(
    text: widget.product?.stock.toString(),
  );
  late final _description = TextEditingController(
    text: widget.product?.description,
  );
  late String? _type = widget.product?.type;
  late String? _location =
      widget.product?.location ?? context.read<AppState>().user!.sellerLocation;
  late Uint8List? _image = widget.product?.image;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _stock.dispose();
    _description.dispose();
    super.dispose();
  }

  double? get _stockValue =>
      double.tryParse(_stock.text.trim().replaceAll(',', '.'));

  Future<void> _pickImage() => guard(context, () async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 75,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (bytes.length > _maxImageBytes) {
      throw const AppError('Зураг 700KB-аас бага байх ёстой.');
    }
    if (mounted) setState(() => _image = bytes);
  });

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final saved = await guard(
      context,
      () => context.read<AppState>().run(
        (repo, user) => repo.saveProduct(
          user,
          widget.product?.id,
          values: {
            'name': _name.text.trim(),
            'type': _type,
            'price': int.parse(_price.text),
            'stock': _stockValue,
            'location': _location,
            'description': _description.text.trim(),
          },
          image: _image,
        ),
      ),
    );
    if (saved && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.product == null ? 'Зар нэмэх' : 'Зар засах'),
    ),
    body: Form(
      key: _form,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          spacing: 12,
          children: [
            AppCard(
              padding: EdgeInsets.zero,
              onTap: _pickImage,
              child: SizedBox(
                height: 180,
                width: double.infinity,
                child: _image == null
                    ? const EmptyView(
                        Icons.add_a_photo_outlined,
                        'Зураг нэмэх (заавал биш)',
                      )
                    : Image.memory(
                        _image!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const EmptyView(
                          Icons.broken_image_outlined,
                          'Зургийг нээж чадсангүй',
                        ),
                      ),
              ),
            ),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Махны нэр'),
              validator: validateRequired,
            ),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Төрөл'),
              items: [
                for (final type in meatTypes.keys)
                  DropdownMenuItem(value: type, child: Text(type)),
              ],
              onChanged: (v) => _type = v,
              validator: (v) => v == null ? 'Төрлөө сонгоно уу' : null,
            ),
            TextFormField(
              controller: _price,
              decoration: const InputDecoration(labelText: '1 кг-ын үнэ (₮)'),
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(7),
              ],
              validator: (v) =>
                  (int.tryParse(v ?? '') ?? 0) > 0 ? null : 'Үнээ оруулна уу',
            ),
            TextFormField(
              controller: _stock,
              decoration: const InputDecoration(labelText: 'Үлдэгдэл (кг)'),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp('[0-9.,]')),
                LengthLimitingTextInputFormatter(7),
              ],
              validator: (_) =>
                  _stockValue == null ? 'Үлдэгдлээ зөв оруулна уу' : null,
            ),
            LocationField(value: _location, onChanged: (v) => _location = v),
            TextFormField(
              controller: _description,
              decoration: const InputDecoration(labelText: 'Тайлбар'),
              maxLines: 4,
              maxLength: 1000,
              validator: validateRequired,
            ),
            SubmitButton('Хадгалах', _submit),
          ],
        ),
      ),
    ),
  );
}
