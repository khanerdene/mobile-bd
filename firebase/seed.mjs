// Туршилтын хэрэглэгч, зар, захиалга, үнэлгээ үүсгэнэ.
//
// Emulator:  npm run seed
// Бодит төсөл: GOOGLE_APPLICATION_CREDENTIALS=<service-account.json>
//             SEED_PASSWORD=<нууц үг> PROJECT_ID=<төслийн id> npm run seed
import { applicationDefault, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, Timestamp } from 'firebase-admin/firestore';

const real = Boolean(process.env.PROJECT_ID);
const password = process.env.SEED_PASSWORD ?? (real ? null : '123456');
if (!password) {
  console.error('Бодит төсөлд SEED_PASSWORD заавал өгнө.');
  process.exit(1);
}
if (!real) {
  process.env.FIREBASE_AUTH_EMULATOR_HOST ??= '127.0.0.1:9099';
  process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080';
}

initializeApp(
  real
    ? { projectId: process.env.PROJECT_ID, credential: applicationDefault() }
    : { projectId: 'demo-makh-market' },
);
const auth = getAuth();
const db = getFirestore();
const daysAgo = (n) => Timestamp.fromMillis(Date.now() - n * 86400000);

if (!(await db.collection('products').limit(1).get()).empty) {
  console.log('Өгөгдөл аль хэдийн байна. Юу ч өөрчилсөнгүй.');
  process.exit(0);
}

async function user(name, email, extra = {}) {
  const existing = await auth.getUserByEmail(email).catch(() => null);
  const { uid } = existing ?? (await auth.createUser({ email, password }));
  await db.doc(`users/${uid}`).set({
    name,
    email,
    isAdmin: false,
    sellerStatus: 'none',
    payMethod: 'QPay',
    notifyDelivery: true,
    notifyNew: false,
    ...extra,
  });
  return { uid, name };
}

const seller = (sellerStatus, sellerLocation, sellerPhone) => ({
  sellerStatus,
  sellerLocation,
  sellerPhone,
});

await user('Админ', 'admin@test.com', { isAdmin: true });
const dorj = await user(
  'Дорж', 'seller@test.com', seller('approved', 'Төв аймаг', '99110011'));
const sarnai = await user(
  'Сарнай', 'seller2@test.com', seller('approved', 'Архангай аймаг', '88110022'));
const batbold = await user('Батболд', 'test@test.com');
const tuya = await user('Туяа', 'tuya@test.com');
await user(
  'Ганбаатар', 'pending@test.com', seller('pending', 'Хэнтий аймаг', '95110033'));

let age = 10;
async function product(owner, name, type, price, stock, location, description) {
  const ref = db.collection('products').doc();
  await ref.set({
    sellerId: owner.uid,
    sellerName: owner.name,
    name,
    type,
    price,
    stock,
    location,
    description,
    image: null,
    ratingSum: 0,
    ratingCount: 0,
    lastOrderId: null,
    deleted: false,
    createdAt: daysAgo(age--),
  });
  return { id: ref.id, owner, name, price };
}

const beef = await product(dorj, 'Үхрийн мах', 'Үхэр', 25000, 80, 'Төв аймаг',
  'Бэлчээрийн үхрийн ястай мах. Шөл, хуурганд тохиромжтой.');
await product(dorj, 'Үхрийн цул мах', 'Үхэр', 32500, 45, 'Дархан хот',
  'Ясгүй, цэвэрлэсэн цул мах. Бууз, хуушуурт тохиромжтой.');
const mutton = await product(sarnai, 'Хонины мах', 'Хонь', 18000, 120,
  'Архангай аймаг', 'Хангайн бэлчээрийн хонины ястай мах.');
await product(sarnai, 'Хонины гуя', 'Хонь', 21000, 30, 'Архангай аймаг',
  'Бүтэн гуя. Шарах, жигнэхэд тохиромжтой.');
await product(dorj, 'Ямааны мах', 'Ямаа', 15500, 60, 'Өмнөговь аймаг',
  'Говийн ямааны өөх багатай мах.');
const horse = await product(sarnai, 'Адууны мах', 'Адуу', 17000, 90,
  'Сүхбаатар аймаг', 'Өвлийн идшинд тохиромжтой адууны мах.');
await product(sarnai, 'Тэмээний мах', 'Тэмээ', 16000, 40, 'Дундговь аймаг',
  'Говийн тэмээний ястай мах.');

await db.collection(`users/${batbold.uid}/addresses`).add({
  name: 'Батболд',
  phone: '99001122',
  city: 'Улаанбаатар хот',
  detail: '50-р байр, 10 тоот',
  isDefault: true,
});

async function delivered(buyer, item, kg) {
  const ref = db.collection('orders').doc();
  await ref.set({
    buyerId: buyer.uid,
    buyerName: buyer.name,
    sellerId: item.owner.uid,
    sellerName: item.owner.name,
    address: 'Улаанбаатар хот, 50-р байр, 10 тоот',
    payMethod: 'QPay',
    deliveryFee: 7000,
    status: 'delivered',
    createdAt: daysAgo(3),
    items: { [item.id]: { name: item.name, price: item.price, kg } },
    productIds: [item.id],
  });
  return ref.id;
}

async function review(buyer, item, orderId, rating, comment) {
  await db.doc(`reviews/${item.id}_${buyer.uid}`).set({
    productId: item.id,
    productName: item.name,
    userId: buyer.uid,
    userName: buyer.name,
    orderId,
    rating,
    comment,
    createdAt: daysAgo(1),
  });
  await db.doc(`products/${item.id}`).update({ ratingSum: rating, ratingCount: 1 });
}

await delivered(batbold, beef, 3);
await review(tuya, beef, await delivered(tuya, beef, 2), 5,
  'Шинэхэн мах байна, хүргэлт хурдан.');
await review(tuya, mutton, await delivered(tuya, mutton, 5), 4, 'Амттай, чанартай.');
await review(tuya, horse, await delivered(tuya, horse, 4), 5, '');

console.log('Туршилтын өгөгдөл бэлэн.');
