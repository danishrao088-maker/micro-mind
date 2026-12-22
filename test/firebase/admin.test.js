const assert = require('node:assert/strict');
const { dirname, join } = require('node:path');
const { after, before, test } = require('node:test');
const { chromium } = require('playwright');

const project = 'demo-nutriscan';
const sdk = dirname(require.resolve('firebase/package.json'));
const documents = `http://127.0.0.1:8080/v1/projects/${project}/databases/(default)/documents`;
const owner = { Authorization: 'Bearer owner', 'Content-Type': 'application/json' };

let browser;
let page;
const problems = [];

async function send(url, body, method = 'POST') {
  const response = await fetch(url, { method, headers: owner, body: JSON.stringify(body) });
  assert.ok(response.ok, `${url}: ${response.status} ${await response.clone().text()}`);
  return response.json();
}

const createUser = async (email) => (await send(
  'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo',
  { email, password: 'secret123', returnSecureToken: true },
)).localId;

const put = (path, fields) => send(`${documents}/${path}`, { fields }, 'PATCH');

async function read(path) {
  return (await (await fetch(`${documents}/${path}`, { headers: owner })).json()).fields;
}

async function signIn(email, password = 'secret123') {
  await page.fill('#email', email);
  await page.fill('#password', password);
  await page.click('#login-form button');
}

before(async () => {
  const boss = await createUser('boss@example.com');
  const user = await createUser('user@example.com');
  await put(`admins/${boss}`, {});
  await put(`userIndex/${user}`, {});
  await put('scanStats/mango', { name: { stringValue: 'Mango' }, count: { integerValue: 7 } });
  await put('recipeStats/x', {
    name: { stringValue: '<img src=x onerror=alert(1)>' }, count: { integerValue: 3 },
  });

  browser = await chromium.launch();
  page = await browser.newPage();
  page.on('pageerror', (error) => problems.push(error.message));
  page.on('dialog', (dialog) => {
    if (dialog.type() !== 'confirm') problems.push(`dialog: ${dialog.message()}`);
    dialog.accept();
  });
  // Hosting normally supplies these files; tests use the installed SDK.
  await page.route('**/__/firebase/**', (route) => {
    const file = new URL(route.request().url()).pathname.split('/').pop();
    return file === 'init.js'
      ? route.fulfill({
        contentType: 'text/javascript',
        body: `firebase.initializeApp({ projectId: '${project}', apiKey: 'demo' });
          firebase.auth().useEmulator('http://127.0.0.1:9099', { disableWarnings: true });
          firebase.firestore().useEmulator('127.0.0.1', 8080);`,
      })
      : route.fulfill({ path: join(sdk, file), contentType: 'text/javascript' });
  });
  await page.goto('http://127.0.0.1:5000/');
});
after(() => browser?.close());

test('normal users and wrong passwords are refused', async () => {
  await signIn('boss@example.com', 'wrong-password');
  await page.getByText('Wrong email or password.').waitFor();
  await signIn('user@example.com');
  await page.getByText('This account is not an admin.').waitFor();
  assert.equal(await page.isVisible('#panel'), false);
});

test('an admin sees totals', async () => {
  await signIn('boss@example.com');
  await page.getByText('Mango').waitFor();
  assert.equal(await page.textContent('#user-count'), '1');
  // Names come from users, so they must be shown as text, never as HTML.
  assert.equal(await page.locator('#recipes img').count(), 0);
  if (process.env.SHOTS) await page.screenshot({ path: `${process.env.SHOTS}/admin1.png` });
});

test('an admin adds, edits and deletes foods', async () => {
  await page.click('[data-tab=foods]');
  await page.getByRole('cell', { name: 'Mango (Aam)', exact: true }).waitFor();
  if (process.env.SHOTS) await page.screenshot({ path: `${process.env.SHOTS}/admin2.png` });

  await page.click('#add-food');
  await page.fill('[name=name]', 'Falsa');
  for (const [key, value] of Object.entries({
    calories: 72, carbs: 14.7, protein: 1.3, fat: 0.9, fiber: 1.2,
  })) await page.fill(`#food-form [name=${key}]`, String(value));
  await page.click('#food-form .primary');
  await page.getByText('Falsa saved.').waitFor();
  const falsa = await read('foods/falsa');
  assert.equal(falsa.category.stringValue, 'fruit');
  assert.ok(falsa.updatedAt.timestampValue);

  await page.click('[aria-label="Edit Mango (Aam)"]');
  await page.fill('#food-form [name=calories]', '61');
  await page.click('#food-form .primary');
  await page.getByText('Mango (Aam) saved.').waitFor();
  assert.equal((await read('foods/mango')).calories.integerValue, '61');

  await page.click('[aria-label="Delete Apple"]');
  await page.getByText('Apple deleted.').waitFor();
  assert.equal((await read('foods/apple')).deleted.booleanValue, true);

  // After a reload the bundled list and the saved changes must agree.
  await page.reload();
  await page.click('[data-tab=foods]');
  await page.getByRole('cell', { name: 'Falsa', exact: true }).waitFor();
  assert.equal(await page.locator('[aria-label="Edit Apple"]').count(), 0);
});

test('an admin edits the disclaimers', async () => {
  await page.click('[data-tab=content]');
  await page.waitForFunction(() => document.querySelector('[name=medical]').value);
  if (process.env.SHOTS) await page.screenshot({ path: `${process.env.SHOTS}/admin3.png` });
  await page.fill('[name=announcement]', 'Ramadan recipes are here');
  await page.click('#content-form .primary');
  await page.getByText('Published.').waitFor();
  const saved = await read('content/app');
  assert.equal(saved.announcement.stringValue, 'Ramadan recipes are here');
  assert.match(saved.photo.stringValue, /NOT be saved/);
  await page.click('#sign-out');
  await page.waitForSelector('#login-form');
  assert.deepEqual(problems, []);
});
