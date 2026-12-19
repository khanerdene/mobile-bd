// Firestore-ийн дүрмийн тест. Emulator ажиллаж байх үед: npm test
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, test } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
  writeBatch,
} from 'firebase/firestore';

let env;
const as = (uid) =>
  env.authenticatedContext(uid, { email: `${uid}@test.com` }).firestore();

const profile = (uid, extra = {}) => ({
  name: uid,
  email: `${uid}@test.com`,
  isAdmin: false,
  sellerStatus: 'none',
  payMethod: 'QPay',
  notifyDelivery: true,
  notifyNew: false,
  ...extra,
});

const product = (extra = {}) => ({
  sellerId: 'seller',
  sellerName: 'seller',
  name: 'Мах',
  type: 'Үхэр',
  price: 1000,
  stock: 10.3,
  location: 'Төв аймаг',
  description: 'Тайлбар',
  image: null,
  ratingSum: 0,
  ratingCount: 0,
  lastOrderId: null,
  deleted: false,
  createdAt: serverTimestamp(),
  ...extra,
});

const order = (items, extra = {}) => ({
  buyerId: 'buyer',
  buyerName: 'buyer',
  sellerId: 'seller',
  sellerName: 'seller',
  address: 'УБ',
  payMethod: 'QPay',
  deliveryFee: 7000,
  status: 'pending',
  createdAt: serverTimestamp(),
  items,
  productIds: Object.keys(items),
  ...extra,
});

const item = (extra = {}) => ({ name: 'Мах', price: 1000, kg: 2.5, ...extra });

function buy(db, { items = { p1: item() }, extra, stock = 10.3 - 2.5 } = {}) {
  const batch = writeBatch(db);
  batch.set(doc(db, 'orders/o1'), order(items, extra));
  for (const id of Object.keys(items)) {
    batch.update(doc(db, 'products', id), { stock, lastOrderId: 'o1' });
  }
  return batch.commit();
}

function review(db, uid, { rating = 4, sum = 4, count = 1, orderId = 'done' } = {}) {
  const batch = writeBatch(db);
  batch.set(doc(db, `reviews/p1_${uid}`), {
    productId: 'p1',
    productName: 'Мах',
    userId: uid,
    userName: uid,
    orderId,
    rating,
    comment: '',
    createdAt: serverTimestamp(),
  });
  batch.update(doc(db, 'products/p1'), { ratingSum: sum, ratingCount: count });
  return batch.commit();
}

const seed = (write) =>
  env.withSecurityRulesDisabled((context) => write(context.firestore()));

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-rules-test',
    firestore: {
      host: '127.0.0.1',
      port: 8080,
      rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'),
    },
  });
});
after(() => env.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await seed(async (db) => {
    await setDoc(doc(db, 'users/buyer'), profile('buyer'));
    await setDoc(doc(db, 'users/admin'), profile('admin', { isAdmin: true }));
    await setDoc(
      doc(db, 'users/seller'), profile('seller', { sellerStatus: 'approved' }));
    for (let i = 1; i <= 9; i++) await setDoc(doc(db, `products/p${i}`), product());
    await setDoc(
      doc(db, 'orders/done'), order({ p1: item() }, { status: 'delivered' }));
  });
});

test('профайл: зөвхөн өөрийнхөө, эрхээ өөрөө нэмж чадахгүй', async () => {
  const db = as('new');
  await assertFails(setDoc(doc(db, 'users/new'), profile('new', { isAdmin: true })));
  await assertFails(
    setDoc(doc(db, 'users/new'), profile('new', { sellerStatus: 'approved' })));
  await assertFails(setDoc(doc(db, 'users/other'), profile('other')));
  await assertSucceeds(getDoc(doc(db, 'users/new')));
  await assertSucceeds(setDoc(doc(db, 'users/new'), profile('new')));
  await assertFails(getDoc(doc(db, 'users/buyer')));
  await assertFails(updateDoc(doc(db, 'users/new'), { isAdmin: true }));
  await assertFails(updateDoc(doc(db, 'users/new'), { sellerStatus: 'approved' }));
  await assertSucceeds(updateDoc(doc(db, 'users/new'), { payMethod: 'MonPay' }));
  await assertFails(
    getDoc(doc(env.unauthenticatedContext().firestore(), 'products/p1')));
});

test('худалдагчийн хүсэлтийг зөвхөн админ батална', async () => {
  await assertSucceeds(
    updateDoc(doc(as('buyer'), 'users/buyer'), {
      sellerStatus: 'pending', sellerLocation: 'УБ', sellerPhone: '99112233',
    }));
  const pending = (db) =>
    getDocs(query(collection(db, 'users'), where('sellerStatus', '==', 'pending')));
  await assertFails(pending(as('seller')));
  await assertSucceeds(pending(as('admin')));
  await assertFails(
    updateDoc(doc(as('seller'), 'users/buyer'), { sellerStatus: 'approved' }));
  await assertSucceeds(
    updateDoc(doc(as('admin'), 'users/buyer'), { sellerStatus: 'approved' }));
});

test('сагс, хаягийг бусад хүн харахгүй', async () => {
  await assertSucceeds(setDoc(doc(as('buyer'), 'users/buyer/cart/p1'), { kg: 1 }));
  await assertFails(getDoc(doc(as('seller'), 'users/buyer/cart/p1')));
  await assertFails(getDocs(collection(as('seller'), 'users/buyer/addresses')));
});

test('зарыг зөвхөн баталгаажсан эзэн нь удирдана', async () => {
  await assertSucceeds(setDoc(doc(as('seller'), 'products/n'), product()));
  await assertFails(
    setDoc(doc(as('buyer'), 'products/n2'),
      product({ sellerId: 'buyer', sellerName: 'buyer' })));
  await assertFails(
    setDoc(doc(as('seller'), 'products/n3'), product({ ratingSum: 5, ratingCount: 1 })));
  await assertSucceeds(updateDoc(doc(as('seller'), 'products/p1'), { price: 2000 }));
  await assertFails(updateDoc(doc(as('seller'), 'products/p1'), { price: -1 }));
  await assertFails(updateDoc(doc(as('seller'), 'products/p1'), { ratingSum: 5 }));
  await assertFails(updateDoc(doc(as('buyer'), 'products/p1'), { price: 1 }));
  await assertFails(updateDoc(doc(as('buyer'), 'products/p1'), { stock: 0 }));
  await assertFails(updateDoc(doc(as('admin'), 'products/p1'), { price: 1 }));
  await assertSucceeds(updateDoc(doc(as('admin'), 'products/p1'), { deleted: true }));
});

test('захиалга үлдэгдэл, үнэтэйгээ таарсан үед л үүснэ', async () => {
  const db = as('buyer');
  await assertFails(buy(db, { items: { p1: item({ price: 1 }) } }));
  await assertFails(buy(db, { stock: 10.3 }));
  await assertFails(buy(db, { items: { p1: item({ kg: 11 }) }, stock: 10.3 - 11 }));
  await assertFails(buy(db, { extra: { deliveryFee: 0 } }));
  await assertFails(buy(db, { extra: { status: 'approved' } }));
  await assertFails(setDoc(doc(db, 'orders/o1'), order({ p1: item() })));
  await assertFails(buy(as('seller'), { extra: { buyerId: 'seller' } }));
  await assertSucceeds(buy(db));
  // Нэг захиалгаар дахин хасч болохгүй.
  await assertFails(
    updateDoc(doc(db, 'products/p1'), { stock: 10.3 - 5, lastOrderId: 'o1' }));
});

test('нэг удаад 8 хүртэл төрлийн мах захиална', async () => {
  const items = (n) =>
    Object.fromEntries(Array.from({ length: n }, (_, i) => [`p${i + 1}`, item()]));
  await assertFails(buy(as('buyer'), { items: items(9) }));
  await assertSucceeds(buy(as('buyer'), { items: items(8) }));
});

test('8 өөр худалдагчаас зэрэг захиалж болно', async () => {
  await seed(async (db) => {
    for (let i = 1; i <= 8; i++) {
      await updateDoc(doc(db, `products/p${i}`), { sellerId: `s${i}` });
    }
  });
  const db = as('buyer');
  const batch = writeBatch(db);
  for (let i = 1; i <= 8; i++) {
    batch.set(doc(db, `orders/m${i}`),
      order({ [`p${i}`]: item() }, { sellerId: `s${i}` }));
    batch.update(doc(db, `products/p${i}`),
      { stock: 10.3 - 2.5, lastOrderId: `m${i}` });
  }
  await assertSucceeds(batch.commit());
});

test('захиалгыг талууд л харж, худалдагч л төлөв солино', async () => {
  await buy(as('buyer'));
  const mine = (db, field, uid) =>
    getDocs(query(collection(db, 'orders'), where(field, '==', uid)));
  await assertSucceeds(mine(as('buyer'), 'buyerId', 'buyer'));
  await assertSucceeds(mine(as('seller'), 'sellerId', 'seller'));
  await assertFails(mine(as('other'), 'buyerId', 'buyer'));
  await assertSucceeds(getDocs(collection(as('admin'), 'orders')));

  const set = (uid, status) => updateDoc(doc(as(uid), 'orders/o1'), { status });
  await assertFails(set('buyer', 'approved'));
  await assertFails(set('seller', 'delivered'));
  await assertSucceeds(set('seller', 'approved'));
  await assertSucceeds(set('seller', 'delivered'));
  await assertFails(set('seller', 'cancelled'));
});

test('хүргэгдсэн махыг л үнэлж, нийлбэр нь таарсан байна', async () => {
  const db = as('buyer');
  await assertFails(review(as('seller'), 'seller'));
  await assertFails(review(db, 'buyer', { rating: 6, sum: 6 }));
  await assertFails(review(db, 'buyer', { sum: 50 }));
  await assertFails(review(db, 'buyer', { count: 10 }));
  await assertSucceeds(review(db, 'buyer'));
  await assertSucceeds(review(db, 'buyer', { rating: 2, sum: 2 }));
  await assertFails(updateDoc(doc(db, 'products/p1'), { ratingSum: 5 }));
  await assertFails(deleteDoc(doc(db, 'reviews/p1_buyer')));

  const remove = (uid) => {
    const d = as(uid);
    const batch = writeBatch(d);
    batch.delete(doc(d, 'reviews/p1_buyer'));
    batch.update(doc(d, 'products/p1'), { ratingSum: 0, ratingCount: 0 });
    return batch.commit();
  };
  await assertFails(remove('seller'));
  await assertSucceeds(remove('admin'));
});

test('хүргэгдээгүй захиалгаар үнэлгээ өгөхгүй', async () => {
  await buy(as('buyer'));
  await assertFails(review(as('buyer'), 'buyer', { orderId: 'o1' }));
});
