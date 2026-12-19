import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../firebase_options.dart';
import 'repository.dart';

/// `--dart-define=EMULATOR=true` бол компьютер дээрх Firebase emulator-той
/// холбогдоно (firebase.json дахь портууд).
const _useEmulator = bool.fromEnvironment('EMULATOR');

Future<Repository> connectFirebase() async {
  if (_useEmulator) {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'demo-key',
        appId: '1:1:web:1',
        messagingSenderId: '1',
        projectId: 'demo-makh-market',
      ),
    );
    await FirebaseAuth.instance.useAuthEmulator('127.0.0.1', 9099);
    FirebaseFirestore.instance.useFirestoreEmulator('127.0.0.1', 8080);
  } else {
    final options = DefaultFirebaseOptions.currentPlatform;
    if (options.projectId.startsWith('demo-')) {
      throw const AppError(
        'Firebase төсөл холбоогүй байна.\n'
        'README.md-ийн "Firebase холбох" хэсгийг үзнэ үү.',
      );
    }
    await Firebase.initializeApp(options: options);
  }
  return Repository(FirebaseFirestore.instance, FirebaseAuth.instance);
}
