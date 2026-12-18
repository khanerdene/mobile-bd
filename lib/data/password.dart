import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

const _iterations = 20000;

/// Нууц үгийг PBKDF2-HMAC-SHA256-аар хэшилнэ.
/// Хадгалах хэлбэр: `давталт:salt:hash`.
Future<String> hashPassword(String password) {
  final random = Random.secure();
  final salt = List.generate(16, (_) => random.nextInt(256));
  return compute(_hash, (password, salt, _iterations));
}

Future<bool> verifyPassword(String password, String stored) async {
  final parts = stored.split(':');
  final salt = base64Decode(parts[1]);
  final actual = await compute(_hash, (password, salt, int.parse(parts[0])));
  return actual == stored;
}

String _hash((String, List<int>, int) input) {
  final (password, salt, iterations) = input;
  final hmac = Hmac(sha256, utf8.encode(password));
  var block = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
  final result = Uint8List.fromList(block);
  for (var i = 1; i < iterations; i++) {
    block = hmac.convert(block).bytes;
    for (var j = 0; j < result.length; j++) {
      result[j] ^= block[j];
    }
  }
  return '$iterations:${base64Encode(salt)}:${base64Encode(result)}';
}
