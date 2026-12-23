# NutriScan AI (MicroMinds)

Android app (Flutter) for recipes from the ingredients you have, a live fruit and
vegetable scanner, and a 7-day diet and exercise plan. A small web page lets an
admin manage foods and app text.

## Run in Android Studio

1. Install Flutter 3.47 or newer and the Flutter plugin, then open this folder.
2. Create a free API key at [console.groq.com](https://console.groq.com/keys) and
   save it in a file named `.env` in this folder (Git ignores it):

   ```json
   {"GROQ_API_KEY":"your_api_key"}
   ```

3. In **Run > Edit Configurations**, set **Additional run args** to
   `--dart-define-from-file=.env`.
4. Run on a real phone. The emulator works too, but its camera is not useful for
   the scanner.

From a terminal:

```bash
flutter run --dart-define-from-file=.env
```

```bash
flutter build apk --release --split-per-abi --dart-define-from-file=.env
```

## Firebase setup (once)

Use an account with access to the `foodrecipe-c1c33` project, or run
`flutterfire configure` to use your own project.

1. **Authentication > Sign-in method**: enable Email/Password and Google.
2. **Project settings > Android app**: add the SHA-1 and SHA-256 of every computer
   that builds the app. Google sign-in fails without them. To print them:

   ```bash
   cd android && ./gradlew signingReport
   ```

3. **Firestore Database**: create the database in production mode.
4. **Project settings > Your apps**: add a **Web** app and link it to Firebase Hosting
   (the admin panel reads its settings from there).
5. Deploy the security rules and the admin panel:

   ```bash
   npx firebase-tools@14 deploy --only firestore:rules,database,hosting --project foodrecipe-c1c33
   ```

6. Make an admin: create the user under **Authentication > Users**, copy the UID,
   then add an empty Firestore document `admins/<UID>`. Sign in at
   `https://foodrecipe-c1c33.web.app`.

All of this fits in Firebase's free Spark plan.

## Features

| Feature | How it works |
| --- | --- |
| Sign-in | Firebase Auth: email/password and Google |
| Health profile | BMI, goal and conditions; stored in Firestore, readable only by the owner |
| Body analysis | ML Kit finds the outline, a custom TFLite model classifies it on the phone; the photo is deleted at once |
| Recipes | Groq (`openai/gpt-oss-20b`); missing items become a shopping list; ratings stay on the phone and steer later results |
| Scanner | Custom TFLite model run by ML Kit; nutrition comes from a local SQLite database (157 foods, mostly USDA SR28 values) |
| 7-day plan | Meals from Groq, adjusted to medical conditions; exercises chosen by body type with video links |
| Admin panel | `admin/`: food database, anonymous totals, disclaimers and privacy policy |

Also included: recipe search (TheMealDB), pantry, grocery list, water tracker,
cooking chat and notifications.

## Limits to know

- **Groq's free quota is per API key, so all users share it.** When it is used up
  the app asks the user to try again later.
- **A key inside an app can be extracted.** This is acceptable for a demo. Before a
  public release, move the Groq calls to a small server.
- **The models are estimates.** Measured on photos kept out of training
  (`ml/results/`): the scanner knows 67 foods and is right for 82% of photos (91%
  of phone photos, but many of those come from the same markets as the training
  photos; 69% of harder web photos). When it is confident enough to answer, about
  91% of answers are right. It is weak on celery, persimmon, spring onion,
  Brussels sprouts, blueberry, coriander, fig and jackfruit. The dates test
  photos all come from one studio set. The body model is right for 78% of people,
  and its "Underweight" result is usually wrong. The app shows BMI next to the
  photo result, and users can correct both models.
- The food list has 157 fruits and vegetables. Those the scanner was not trained
  on, such as okra and apricot, are found through the name search.

## Code

MVVM with Provider: `lib/src/models`, `services`, `viewmodels` and `views`.
`main.dart` wires them together.

Tests:

```bash
flutter test
```

```bash
cd test/firebase && npm install && npx playwright install chromium && npm test
```

The second command tests the security rules and the admin panel in the Firebase
emulator (needs Java 21).

To add bundled foods, edit `ml/build_foods.py` and run it, then raise `version` in
`food_database.dart` so installed apps receive them. When the bundled foods or default texts change, update the admin panel's copies:

```bash
cp assets/data/foods.json admin/foods.json && UPDATE_ADMIN_DEFAULTS=1 flutter test test/admin_defaults_test.dart
```

## Training the models

Scripts are in `ml/`; each explains its data source and usage at the top.

- `train_body_model.py`: ANSUR II body measurements (public domain).
- `download_food_images.py`, `download_negatives.py`, `add_grocery_photos.py`,
  `prepare_dataset.py`, `train_food_model.py`, `add_metadata.py`: Open Images V7,
  GroceryStoreDataset, LVIS/COCO, RawRipe, the Kaggle "Vegetable Image Dataset" and
  "Fruits and Vegetables Image Recognition" sets, and UCI date fruit photos.
- `build_foods.py`: adds foods to the nutrition list from USDA SR28.

Exercise videos are links to YouTube and belong to their creators.
