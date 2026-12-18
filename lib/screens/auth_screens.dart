import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../widgets/common.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) => const _AuthForm(isRegister: false);
}

class RegisterScreen extends StatelessWidget {
  const RegisterScreen({super.key});

  @override
  Widget build(BuildContext context) => const _AuthForm(isRegister: true);
}

class _AuthForm extends StatefulWidget {
  const _AuthForm({required this.isRegister});
  final bool isRegister;

  @override
  State<_AuthForm> createState() => _AuthFormState();
}

class _AuthFormState extends State<_AuthForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hidden = true;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    // Гарыг хаана.
    FocusManager.instance.primaryFocus?.unfocus();
    final app = context.read<AppState>();
    await guard(
      context,
      () => widget.isRegister
          ? app.register(_name.text, _email.text, _password.text)
          : app.login(_email.text, _password.text),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isRegister = widget.isRegister;
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        children: [
          BigTitle(isRegister ? 'Бүртгэл үүсгэх' : 'Нэвтрэх'),
          const SizedBox(height: 40),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Form(
              key: _form,
              child: Column(
                children: [
                  if (isRegister) ...[
                    TextFormField(
                      controller: _name,
                      decoration: const InputDecoration(labelText: 'Нэр'),
                      textInputAction: TextInputAction.next,
                      validator: validateRequired,
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextFormField(
                    controller: _email,
                    decoration: const InputDecoration(labelText: 'И-мэйл'),
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    validator: validateEmail,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _password,
                    obscureText: _hidden,
                    decoration: InputDecoration(
                      labelText: 'Нууц үг',
                      suffixIcon: IconButton(
                        tooltip: _hidden ? 'Харуулах' : 'Нуух',
                        icon: Icon(
                          _hidden ? Icons.visibility_off : Icons.visibility,
                        ),
                        onPressed: () => setState(() => _hidden = !_hidden),
                      ),
                    ),
                    validator: isRegister ? validatePassword : validateRequired,
                  ),
                  const SizedBox(height: 24),
                  SubmitButton(isRegister ? 'Бүртгүүлэх' : 'Нэвтрэх', _submit),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => isRegister
                        ? Navigator.pop(context)
                        : push(context, const RegisterScreen()),
                    child: Text(
                      isRegister
                          ? 'Бүртгэлтэй юу? Нэвтрэх'
                          : 'Бүртгэлгүй юу? Бүртгүүлэх',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
