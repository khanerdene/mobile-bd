import 'package:intl/intl.dart';

const appName = 'Мах Маркет';

/// Нэг худалдагчаас хийх нэг хүргэлтийн төлбөр (₮).
const deliveryFee = 7000;

/// Жин сонгох алхам ба хамгийн бага захиалга (кг).
const kgStep = 0.5;

const meatTypes = {
  'Үхэр': '🐄',
  'Хонь': '🐑',
  'Ямаа': '🐐',
  'Адуу': '🐎',
  'Тэмээ': '🐪',
  'Тахиа': '🐔',
  'Бусад': '🥩',
};

const payMethods = ['QPay', 'MonPay', 'Карт'];

const locations = [
  'Улаанбаатар хот',
  'Дархан хот',
  'Эрдэнэт хот',
  'Архангай аймаг',
  'Баян-Өлгий аймаг',
  'Баянхонгор аймаг',
  'Булган аймаг',
  'Говь-Алтай аймаг',
  'Говьсүмбэр аймаг',
  'Дархан-Уул аймаг',
  'Дорноговь аймаг',
  'Дорнод аймаг',
  'Дундговь аймаг',
  'Завхан аймаг',
  'Орхон аймаг',
  'Өвөрхангай аймаг',
  'Өмнөговь аймаг',
  'Сүхбаатар аймаг',
  'Сэлэнгэ аймаг',
  'Төв аймаг',
  'Увс аймаг',
  'Ховд аймаг',
  'Хөвсгөл аймаг',
  'Хэнтий аймаг',
];

final _money = NumberFormat('#,##0');
final _kg = NumberFormat('0.##');

String formatMoney(int amount) => '${_money.format(amount)}₮';
String formatKg(double kg) => '${_kg.format(kg)} кг';
String formatDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);
