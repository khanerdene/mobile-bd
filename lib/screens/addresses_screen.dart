import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class AddressesScreen extends StatelessWidget {
  const AddressesScreen({super.key, this.selecting = false});

  /// true бол сонгосон хаягаа буцаана (тооцооны дэлгэцээс).
  final bool selecting;

  void _edit(BuildContext context, [Address? address]) =>
      showFormSheet<void>(context, _AddressForm(address));

  Future<void> _delete(BuildContext context, Address address) async {
    if (!await confirm(context, 'Энэ хаягийг устгах уу?')) return;
    if (!context.mounted) return;
    await guard(
      context,
      () => context.read<AppState>().run(
        (repo, user) => repo.deleteAddress(user, address),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Хүргэлтийн хаягууд')),
    body: Loader<List<Address>>(
      load: (repo, user) => repo.addresses(user.id),
      builder: (context, addresses) => addresses.isEmpty
          ? const EmptyView(Icons.location_off_outlined, 'Хаяг алга байна.')
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: addresses.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                final address = addresses[i];
                return AppCard(
                  onTap: selecting
                      ? () => Navigator.pop(context, address)
                      : null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(address.text, style: const TextStyle(height: 1.5)),
                      const SizedBox(height: 4),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (address.isDefault)
                            const Padding(
                              padding: EdgeInsets.only(right: 12),
                              child: Text(
                                'Үндсэн хаяг',
                                style: TextStyle(color: AppColors.green),
                              ),
                            )
                          else
                            TextButton(
                              onPressed: () => guard(
                                context,
                                () => context.read<AppState>().run(
                                  (repo, user) =>
                                      repo.setDefaultAddress(user, address.id),
                                ),
                              ),
                              child: const Text('Үндсэн болгох'),
                            ),
                          TextButton(
                            onPressed: () => _edit(context, address),
                            child: const Text('Засах'),
                          ),
                          TextButton(
                            onPressed: () => _delete(context, address),
                            child: const Text('Устгах'),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
    ),
    bottomNavigationBar: SafeArea(
      minimum: const EdgeInsets.all(16),
      child: FilledButton(
        onPressed: () => _edit(context),
        child: const Text('Хаяг нэмэх'),
      ),
    ),
  );
}

class _AddressForm extends StatefulWidget {
  const _AddressForm(this.address);
  final Address? address;

  @override
  State<_AddressForm> createState() => _AddressFormState();
}

class _AddressFormState extends State<_AddressForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(
    text: widget.address?.name ?? context.read<AppState>().user!.name,
  );
  late final _phone = TextEditingController(text: widget.address?.phone);
  late final _detail = TextEditingController(text: widget.address?.detail);
  late String? _city = widget.address?.city;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _detail.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final saved = await guard(
      context,
      () => context.read<AppState>().run(
        (repo, user) => repo.saveAddress(user, widget.address?.id, {
          'name': _name.text.trim(),
          'phone': _phone.text.trim(),
          'city': _city,
          'detail': _detail.text.trim(),
        }),
      ),
    );
    if (saved && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: Column(
      spacing: 12,
      children: [
        SectionTitle(widget.address == null ? 'Хаяг нэмэх' : 'Хаяг засах'),
        TextFormField(
          controller: _name,
          decoration: const InputDecoration(labelText: 'Хүлээн авагчийн нэр'),
          validator: validateRequired,
        ),
        TextFormField(
          controller: _phone,
          decoration: const InputDecoration(labelText: 'Утас'),
          keyboardType: TextInputType.phone,
          validator: validatePhone,
        ),
        LocationField(value: _city, onChanged: (v) => _city = v),
        TextFormField(
          controller: _detail,
          decoration: const InputDecoration(
            labelText: 'Дүүрэг/сум, хороо, байр, тоот',
          ),
          maxLines: 2,
          validator: validateRequired,
        ),
        SubmitButton('Хадгалах', _submit),
      ],
    ),
  );
}
