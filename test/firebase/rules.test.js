const { readFileSync } = require('node:fs');
const { join } = require('node:path');
const { after, before, beforeEach, test } = require('node:test');
const {
  assertFails, assertSucceeds, initializeTestEnvironment,
} = require('@firebase/rules-unit-testing');
const {
  collection, deleteDoc, doc, getDoc, getDocs, increment, serverTimestamp, setDoc,
} = require('firebase/firestore');

let env;
let ali;
let sara;
let admin;
let guest;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-rules',
    firestore: {
      host: '127.0.0.1',
      port: 8080,
      rules: readFileSync(join(__dirname, '../../firestore.rules'), 'utf8'),
    },
  });
  ali = env.authenticatedContext('ali').firestore();
  sara = env.authenticatedContext('sara').firestore();
  admin = env.authenticatedContext('boss').firestore();
  guest = env.unauthenticatedContext().firestore();
});
after(() => env.cleanup());
beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled((context) =>
    setDoc(doc(context.firestore(), 'admins/boss'), {}));
});

const health = { profile: { age: 22 }, updatedAt: serverTimestamp() };

test('a health profile is private to its owner', async () => {
  await assertSucceeds(setDoc(doc(ali, 'health/ali'), health));
  await assertSucceeds(getDoc(doc(ali, 'health/ali')));
  for (const other of [sara, admin, guest]) {
    await assertFails(getDoc(doc(other, 'health/ali')));
    await assertFails(setDoc(doc(other, 'health/ali'), health));
    await assertFails(deleteDoc(doc(other, 'health/ali')));
  }
  await assertFails(getDocs(collection(admin, 'health')));
  await assertFails(setDoc(doc(ali, 'health/ali'), { ...health, photo: 'x' }));
  await assertSucceeds(deleteDoc(doc(ali, 'health/ali')));
});

test('nobody can make themselves an admin', async () => {
  await assertFails(setDoc(doc(ali, 'admins/ali'), {}));
  await assertFails(setDoc(doc(admin, 'admins/ali'), {}));
  await assertSucceeds(getDoc(doc(ali, 'admins/ali')));
  await assertFails(getDoc(doc(ali, 'admins/boss')));
});

test('only admins change foods and app text; signed-in users read them', async () => {
  const food = { name: 'Apple', updatedAt: serverTimestamp() };
  const content = {
    medical: 'a', photo: 'b', scanner: 'c', privacyPolicy: 'd', announcement: '',
  };
  await assertFails(setDoc(doc(ali, 'foods/apple'), food));
  await assertFails(setDoc(doc(ali, 'content/app'), content));
  await assertSucceeds(setDoc(doc(admin, 'foods/apple'), food));
  await assertSucceeds(setDoc(doc(admin, 'content/app'), content));
  await assertSucceeds(getDocs(collection(ali, 'foods')));
  await assertSucceeds(getDoc(doc(ali, 'content/app')));
  await assertFails(getDocs(collection(guest, 'foods')));
});

test('statistics only go up by one and only admins read them', async () => {
  const ref = (db) => doc(db, 'recipeStats/chicken-karahi');
  const add = (n) => ({ name: 'Chicken Karahi', count: increment(n) });
  await assertSucceeds(setDoc(ref(ali), add(1), { merge: true }));
  await assertSucceeds(setDoc(ref(sara), add(1), { merge: true }));
  await assertFails(setDoc(ref(ali), add(50), { merge: true }));
  await assertFails(setDoc(ref(ali), { ...add(1), user: 'ali' }, { merge: true }));
  await assertFails(setDoc(ref(guest), add(1), { merge: true }));
  await assertFails(getDoc(ref(ali)));
  await assertSucceeds(getDoc(ref(admin)));
});

test('users are counted without personal data', async () => {
  const entry = { createdAt: serverTimestamp() };
  await assertSucceeds(getDoc(doc(ali, 'userIndex/ali')));
  await assertFails(setDoc(doc(ali, 'userIndex/ali'), { ...entry, email: 'x' }));
  await assertSucceeds(setDoc(doc(ali, 'userIndex/ali'), entry));
  await assertFails(setDoc(doc(ali, 'userIndex/fake'), entry));
  await assertFails(getDocs(collection(ali, 'userIndex')));
  await assertSucceeds(getDocs(collection(admin, 'userIndex')));
});
