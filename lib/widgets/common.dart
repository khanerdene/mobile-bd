import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../constants.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../state/app_state.dart';
import '../theme.dart';

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// [action]-г ажиллуулж, алдаа гарвал хэрэглэгчид харуулна.
/// Амжилттай бол true буцаана.
Future<bool> guard(
  BuildContext context,
  Future<void> Function() action, {
  String? success,
}) async {
  try {
    await action();
    if (success != null && context.mounted) showMessage(context, success);
    return true;
  } on AppError catch (e) {
    if (context.mounted) showMessage(context, e.message);
  } catch (e, stack) {
    debugPrint('$e\n$stack');
    if (context.mounted) {
      showMessage(context, 'Алдаа гарлаа. Дахин оролдоно уу.');
    }
  }
  return false;
}

Future<bool> confirm(BuildContext context, String question) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(question),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Болих'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Тийм'),
          ),
        ],
      ),
    ) ??
    false;

Future<T?> push<T>(BuildContext context, Widget screen) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => screen));

/// Гарнаас дээш өргөгддөг, гүйлгэгддэг доод цонх.
Future<T?> showFormSheet<T>(BuildContext context, Widget child) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(child: child),
      ),
    );

/// Өгөгдөл уншиж харуулна. `AppState.revision` эсвэл [query] өөрчлөгдвөл
/// дахин уншина; шинэ өгөгдөл ирэх хүртэл өмнөхийг нь харуулсаар байна.
class Loader<T> extends StatefulWidget {
  const Loader({
    super.key,
    required this.load,
    required this.builder,
    this.query,
  });

  final Future<T> Function(Repository repo, User user) load;
  final Widget Function(BuildContext context, T data) builder;
  final Object? query;

  @override
  State<Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<Loader<T>> {
  (T,)? _data;
  bool _failed = false;
  int? _revision;
  int _request = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final revision = context.watch<AppState>().revision;
    if (revision != _revision) {
      _revision = revision;
      _load();
    }
  }

  @override
  void didUpdateWidget(Loader<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query) _load();
  }

  Future<void> _load() async {
    final app = context.read<AppState>();
    final request = ++_request;
    (T,)? data;
    try {
      data = (await widget.load(app.repo, app.user!),);
    } catch (e, stack) {
      debugPrint('$e\n$stack');
    }
    if (!mounted || request != _request) return;
    setState(() {
      _failed = data == null;
      _data = data ?? _data;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_data case (final data,)) return widget.builder(context, data);
    if (_failed) {
      return const EmptyView(Icons.error_outline, 'Өгөгдөл уншиж чадсангүй.');
    }
    return const Center(child: CircularProgressIndicator());
  }
}

/// Үйлдэл дуустал идэвхгүй болж, ачааллаж буйг харуулдаг үндсэн товч.
class SubmitButton extends StatefulWidget {
  const SubmitButton(
    this.label,
    this.onPressed, {
    super.key,
    this.dark = false,
  });

  final String label;
  final Future<void> Function()? onPressed;
  final bool dark;

  @override
  State<SubmitButton> createState() => _SubmitButtonState();
}

class _SubmitButtonState extends State<SubmitButton> {
  bool _busy = false;

  Future<void> _press() async {
    setState(() => _busy = true);
    try {
      await widget.onPressed!();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      style: widget.dark
          ? FilledButton.styleFrom(backgroundColor: AppColors.dark)
          : null,
      onPressed: _busy || widget.onPressed == null ? null : _press,
      child: _busy
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(widget.label),
    ),
  );
}

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(8),
      boxShadow: const [
        BoxShadow(
          color: Color(0x14000000),
          blurRadius: 12,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

/// Загвар дээрх том гарчиг.
class BigTitle extends StatelessWidget {
  const BigTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
    child: Text(
      text,
      style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
  );
}

class EmptyView extends StatelessWidget {
  const EmptyView(this.icon, this.text, {super.key});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: AppColors.gray),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.gray),
          ),
        ],
      ),
    ),
  );
}

class Stars extends StatelessWidget {
  const Stars(this.rating, {super.key, this.count, this.size = 14});
  final double rating;
  final int? count;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 1; i <= 5; i++)
        Icon(
          i <= rating.round() ? Icons.star : Icons.star_border,
          size: size,
          color: i <= rating.round() ? AppColors.star : AppColors.gray,
        ),
      if (count != null)
        Text(
          ' ($count)',
          style: const TextStyle(fontSize: 12, color: AppColors.gray),
        ),
    ],
  );
}

/// Зарын зураг; зураггүй бол махны төрлийн дүрс.
class ProductImage extends StatelessWidget {
  const ProductImage(this.product, {super.key, this.emojiSize = 44});
  final Product product;
  final double emojiSize;

  @override
  Widget build(BuildContext context) {
    final image = product.image;
    if (image != null) {
      return Image.memory(
        image,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _placeholder(),
      );
    }
    return _placeholder();
  }

  Widget _placeholder() => ColoredBox(
    color: const Color(0xFFF6E4E1),
    child: Center(
      child: Text(
        meatTypes[product.type] ?? '🥩',
        style: TextStyle(fontSize: emojiSize),
      ),
    ),
  );
}

class KgStepper extends StatelessWidget {
  const KgStepper({
    super.key,
    required this.kg,
    required this.max,
    required this.onChanged,
  });

  final double kg;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton.outlined(
        tooltip: 'Хасах',
        onPressed: kg - kgStep >= kgStep ? () => onChanged(kg - kgStep) : null,
        icon: const Icon(Icons.remove, size: 18),
      ),
      SizedBox(
        width: 72,
        child: Text(
          formatKg(kg),
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      IconButton.outlined(
        tooltip: 'Нэмэх',
        onPressed: kg + kgStep <= max ? () => onChanged(kg + kgStep) : null,
        icon: const Icon(Icons.add, size: 18),
      ),
    ],
  );
}

/// "Нэр: ........ утга" мөр.
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.bold = false});
  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(label, style: const TextStyle(color: AppColors.gray)),
        ),
        Expanded(
          flex: 3,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Аймаг, хот сонгох талбар.
class LocationField extends StatelessWidget {
  const LocationField({super.key, this.value, required this.onChanged});
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    decoration: const InputDecoration(labelText: 'Аймаг, хот'),
    items: [
      for (final l in locations) DropdownMenuItem(value: l, child: Text(l)),
    ],
    onChanged: onChanged,
    validator: (v) => v == null ? 'Аймаг, хотоо сонгоно уу' : null,
  );
}

String? validateRequired(String? value) =>
    value == null || value.trim().isEmpty ? 'Заавал бөглөнө үү' : null;

String? validatePhone(String? value) =>
    RegExp(r'^\d{8}$').hasMatch(value?.trim() ?? '')
    ? null
    : '8 оронтой дугаар оруулна уу';

String? validateEmail(String? value) =>
    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value?.trim() ?? '')
    ? null
    : 'И-мэйл хаягаа зөв оруулна уу';

String? validatePassword(String? value) =>
    (value ?? '').length < 6 ? 'Хамгийн багадаа 6 тэмдэгт' : null;
