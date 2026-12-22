'use strict';

const $ = (id) => document.getElementById(id);
const auth = firebase.auth();
const db = firebase.firestore();
const now = () => firebase.firestore.FieldValue.serverTimestamp();
const contentFields = ['medical', 'photo', 'scanner', 'privacyPolicy', 'announcement'];
const numberFields = ['calories', 'carbs', 'protein', 'fat', 'fiber'];

let foods = new Map();
let editingId = null;

// The admin session ends when the browser tab is closed.
auth.setPersistence(firebase.auth.Auth.Persistence.SESSION);

function say(text) {
  $('message').textContent = text;
}

/** Runs an action and shows a readable message if it fails. */
async function attempt(action, failure, report = say) {
  try {
    await action();
    return true;
  } catch (error) {
    console.error(error);
    report(error.code === 'permission-denied'
      ? 'This account is not allowed to do that.'
      : failure);
    return false;
  }
}

// ---------------------------------------------------------------- sign-in

auth.onAuthStateChanged(async (user) => {
  let admin = false;
  if (user) {
    try {
      admin = (await db.collection('admins').doc(user.uid).get()).exists;
      if (!admin) $('login-error').textContent = 'This account is not an admin.';
    } catch (error) {
      console.error(error);
      $('login-error').textContent = 'Could not check admin access. Try again.';
    }
    if (!admin) await auth.signOut();
  }
  $('login').hidden = admin;
  $('panel').hidden = !admin;
  if (admin) {
    showTab('analytics');
  } else {
    foods = new Map();
    $('food-rows').replaceChildren();
  }
});

$('login-form').addEventListener('submit', async (event) => {
  event.preventDefault();
  $('login-error').textContent = '';
  try {
    await auth.signInWithEmailAndPassword($('email').value.trim(), $('password').value);
  } catch (error) {
    $('login-error').textContent = error.code === 'auth/too-many-requests'
      ? 'Too many attempts. Try again later.'
      : error.code === 'auth/network-request-failed'
        ? 'No internet connection.'
        : 'Wrong email or password.';
  } finally {
    $('password').value = '';
  }
});

$('sign-out').addEventListener('click', () => auth.signOut());

// ------------------------------------------------------------------- tabs

const loaders = { analytics: loadAnalytics, foods: loadFoods, content: loadContent };

function showTab(name) {
  say('');
  for (const tab of Object.keys(loaders)) $(tab).hidden = tab !== name;
  for (const button of document.querySelectorAll('[data-tab]')) {
    button.classList.toggle('active', button.dataset.tab === name);
  }
  attempt(loaders[name], 'Could not load the data. Check your connection.');
}

for (const button of document.querySelectorAll('[data-tab]')) {
  button.addEventListener('click', () => showTab(button.dataset.tab));
}

// -------------------------------------------------------------- analytics

async function loadAnalytics() {
  const top = (name) => db.collection(name).orderBy('count', 'desc').limit(10).get();
  const [users, recipes, scans] = await Promise.all([
    // Compat SDK has no count(); document ids are never displayed.
    db.collection('userIndex').get(),
    top('recipeStats'),
    top('scanStats'),
  ]);
  $('user-count').textContent = users.size;
  fillRanking('recipes', recipes);
  fillRanking('scans', scans);
}

function fillRanking(id, snapshot) {
  const items = snapshot.docs.map((doc) => {
    const row = document.createElement('li');
    const count = document.createElement('b');
    count.textContent = doc.data().count;
    row.append(doc.data().name, count);
    return row;
  });
  if (!items.length) {
    const empty = document.createElement('p');
    empty.className = 'muted';
    empty.textContent = 'Nothing yet.';
    items.push(empty);
  }
  $(id).replaceChildren(...items);
}

// ------------------------------------------------------------------ foods

/** The bundled list, with the changes saved in Firestore applied on top. */
async function loadFoods() {
  const [response, changes] = await Promise.all([
    fetch('foods.json'),
    db.collection('foods').get(),
  ]);
  if (!response.ok) throw new Error(`foods.json: ${response.status}`);
  const merged = new Map((await response.json()).map((food) => [food.id, food]));
  for (const doc of changes.docs) {
    if (doc.data().deleted) merged.delete(doc.id);
    else merged.set(doc.id, { ...doc.data(), id: doc.id });
  }
  foods = merged;
  drawFoods();
}

function drawFoods() {
  const query = $('food-search').value.trim().toLowerCase();
  const rows = [...foods.values()]
    .filter((food) => food.name.toLowerCase().includes(query))
    .sort((a, b) => a.name.localeCompare(b.name))
    .map((food) => {
      const row = document.createElement('tr');
      for (const key of ['name', 'category', ...numberFields]) {
        row.insertCell().textContent = food[key];
      }
      const actions = row.insertCell();
      for (const [label, action] of [['Edit', openFood], ['Delete', deleteFood]]) {
        const button = document.createElement('button');
        button.textContent = label;
        button.setAttribute('aria-label', `${label} ${food.name}`);
        button.addEventListener('click', () => action(food));
        actions.append(button);
      }
      return row;
    });
  $('food-rows').replaceChildren(...rows);
}

$('food-search').addEventListener('input', drawFoods);
$('add-food').addEventListener('click', () => openFood(null));
$('food-cancel').addEventListener('click', () => $('food-dialog').close());

function openFood(food) {
  editingId = food ? food.id : null;
  const form = $('food-form');
  form.reset();
  $('food-error').textContent = '';
  $('food-title').textContent = food ? `Edit ${food.name}` : 'Add food';
  if (food) {
    for (const key of ['name', 'category', 'tip', ...numberFields]) {
      form.elements[key].value = food[key] ?? '';
    }
  }
  $('food-dialog').showModal();
}

$('food-form').addEventListener('submit', async (event) => {
  event.preventDefault();
  const form = event.target;
  const name = form.elements.name.value.trim();
  const fail = (text) => { $('food-error').textContent = text; };
  const id = editingId ?? name.toLowerCase().replace(/[^a-z0-9]+/g, '_').replace(/^_+|_+$/g, '');
  if (!id) return fail('Enter a name with English letters.');
  if (!editingId && foods.has(id)) return fail('This food already exists.');
  const food = {
    name,
    category: form.elements.category.value,
    tip: form.elements.tip.value.trim(),
  };
  for (const key of numberFields) food[key] = Number(form.elements[key].value);
  if (food.carbs + food.protein + food.fat > 101) {
    return fail('Carbs, protein and fat cannot add up to more than 100 g.');
  }
  const saved = await attempt(
    () => db.collection('foods').doc(id).set({ ...food, deleted: false, updatedAt: now() }),
    'Not saved. Check your connection.',
    fail,
  );
  if (!saved) return;
  foods.set(id, { ...food, id });
  drawFoods();
  $('food-dialog').close();
  say(`${name} saved.`);
});

async function deleteFood(food) {
  if (!confirm(`Delete ${food.name} from the app?`)) return;
  const deleted = await attempt(
    () => db.collection('foods').doc(food.id).set({ deleted: true, updatedAt: now() }),
    'Not deleted. Check your connection.',
  );
  if (!deleted) return;
  foods.delete(food.id);
  drawFoods();
  say(`${food.name} deleted.`);
}

// ---------------------------------------------------------------- content

async function loadContent() {
  const [response, saved] = await Promise.all([
    fetch('content.json'),
    db.collection('content').doc('app').get(),
  ]);
  if (!response.ok) throw new Error(`content.json: ${response.status}`);
  const content = { ...(await response.json()), ...(saved.data() ?? {}) };
  for (const key of contentFields) {
    $('content-form').elements[key].value = content[key] ?? '';
  }
}

$('content-form').addEventListener('submit', async (event) => {
  event.preventDefault();
  const content = Object.fromEntries(
    contentFields.map((key) => [key, event.target.elements[key].value.trim()]),
  );
  if (contentFields.some((key) => key !== 'announcement' && !content[key])) {
    return say('Only the announcement can be empty.');
  }
  if (await attempt(
    () => db.collection('content').doc('app').set(content),
    'Not published. Check your connection.',
  )) say('Published. The app shows it the next time it is opened online.');
});
