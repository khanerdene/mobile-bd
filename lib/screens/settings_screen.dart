import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final user = app.user!;
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        children: [
          const BigTitle('Тохиргоо'),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionTitle('Нууц үг'),
                const SizedBox(height: 12),
                AppCard(
                  onTap: () =>
                      showFormSheet<void>(context, const _PasswordForm()),
                  child: const Row(
                    children: [
                      Expanded(child: Text('••••••••••••')),
                      Text('Шинэчлэх', style: TextStyle(color: AppColors.red)),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
                const SectionTitle('Мэдэгдлүүд'),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeTrackColor: AppColors.green,
                  title: const Text('Хүргэлтийн мэдээлэл'),
                  value: user.notifyDelivery,
                  onChanged: (on) => guard(
                    context,
                    () => app.run((repo, u) => repo.setNotifyDelivery(u, on)),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeTrackColor: AppColors.green,
                  title: const Text('Шинэ зар'),
                  value: user.notifyNew,
                  onChanged: (on) => guard(
                    context,
                    () => app.run((repo, u) => repo.setNotifyNew(u, on)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PasswordForm extends StatefulWidget {
  const _PasswordForm();

  @override
  State<_PasswordForm> createState() => _PasswordFormState();
}

class _PasswordFormState extends State<_PasswordForm> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _repeat = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _repeat.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _error = null);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<AppState>().run(
        (repo, user) => repo.changePassword(user, _current.text, _next.text),
      );
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
      return;
    }
    if (!mounted) return;
    Navigator.pop(context);
    messenger.showSnackBar(
      const SnackBar(content: Text('Нууц үг шинэчлэгдлээ.')),
    );
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: Column(
      spacing: 12,
      children: [
        const SectionTitle('Нууц үг солих'),
        TextFormField(
          controller: _current,
          obscureText: true,
          decoration: InputDecoration(
            labelText: 'Одоогийн нууц үг',
            errorText: _error,
          ),
          validator: validateRequired,
        ),
        TextFormField(
          controller: _next,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Шинэ нууц үг'),
          validator: validatePassword,
        ),
        TextFormField(
          controller: _repeat,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Шинэ нууц үг давтах'),
          validator: (v) => v == _next.text ? null : 'Нууц үг таарахгүй байна',
        ),
        SubmitButton('Хадгалах', _submit),
      ],
    ),
  );
}
