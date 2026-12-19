# Мах Маркет

Баталгаажсан худалдагчаас махыг жингээр (кг) захиалах Flutter аппликейшн.
F.CSM317 Мобайл програмчлал, бие даалтын ажил.

Өгөгдлийн сан нь Cloud Firestore, нэвтрэлт нь Firebase Authentication.

## Firebase холбох (нэг удаа)

1. [Firebase Console](https://console.firebase.google.com) дээр төсөл үүсгэнэ.
2. **Authentication → Sign-in method → Email/Password**-ийг асаана.
3. **Firestore Database → Create database** (production mode) үүсгэнэ.
4. Төслийн хавтаст дараах командуудыг ажиллуулна:

```
npm install -g firebase-tools
firebase login
dart pub global activate flutterfire_cli
flutterfire configure --platforms=android,ios,web
firebase deploy --only firestore:rules --project <төслийн id>
```

`flutterfire configure` нь `lib/firebase_options.dart`-ийг таны төслийн
тохиргоогоор солино. Энэ файлд нууц түлхүүр байхгүй; өгөгдлийг
`firestore.rules` хамгаална, тиймээс дүрмээ заавал deploy хийнэ.

### Анхны админ

Аппаар энгийн хэрэглэгч бүртгүүлээд, Console-ийн Firestore дээр
`users/<uid>` баримтын `isAdmin`-г `true` болгоно. Аппаас админ эрх авах
боломжгүй.

## Ажиллуулах

```
flutter run -d chrome    # эсвэл Android/iOS төхөөрөмж
```

## Firebase төсөлгүйгээр турших (emulator)

Java 25+ шаардлагатай (Android Studio-гийн `jbr` хавтсыг `JAVA_HOME` болгож
болно). Гурван тусдаа терминалд:

```
firebase emulators:start --project demo-makh-market
cd firebase && npm install && npm run seed
flutter run -d chrome --web-port 5001 --dart-define=EMULATOR=true
```

Emulator-ийн өгөгдлийг http://127.0.0.1:4000 дээр харна. Унтраахад устана.
Хөтөч emulator-ийн тохиргоог тухайн порт дээр санадаг тул бодит Firebase-тэй
ажиллуулахдаа өөр порт хэрэглэнэ.

Туршилтын бүртгэл (зөвхөн emulator, нууц үг бүгд `123456`):

| И-мэйл | Эрх |
|---|---|
| test@test.com | Худалдан авагч |
| seller@test.com, seller2@test.com | Худалдагч |
| pending@test.com | Худалдагчийн хүсэлт нь хүлээгдэж буй |
| admin@test.com | Админ |

## Тест

```
flutter test
cd firebase && npm test    # Firestore-ийн дүрэм, emulator ажиллаж байх ёстой
```

## Бүтэц

- `lib/data/` – Firebase холболт, загварууд, `Repository`
- `lib/state/` – нэвтэрсэн хэрэглэгч, сагс, шууд шинэчлэлт (`AppState`)
- `lib/screens/`, `lib/widgets/` – дэлгэц, нийтлэг виджет
- `firestore.rules` – хандалтын эрх, захиалга болон үнэлгээний шалгалт
- `firebase/` – дүрмийн тест, туршилтын өгөгдөл

### Firestore-ийн цуглуулгууд

| Зам | Агуулга |
|---|---|
| `users/{uid}` | Профайл, эрх, тохиргоо |
| `users/{uid}/cart/{productId}` | Сагс |
| `users/{uid}/addresses/{id}` | Хүргэлтийн хаяг |
| `products/{id}` | Зар, үлдэгдэл, үнэлгээний нийлбэр |
| `orders/{id}` | Захиалга, төлөв |
| `reviews/{productId}_{uid}` | Үнэлгээ, сэтгэгдэл |

Төлбөр бодитоор төлөгдөхгүй.
