import 'package:MicroMinds/src/viewmodels/app_state.dart';
import 'package:MicroMinds/src/viewmodels/content_view_model.dart';
import 'package:MicroMinds/src/viewmodels/health_view_model.dart';
import 'package:MicroMinds/src/viewmodels/kitchen_view_model.dart';
import 'package:MicroMinds/src/viewmodels/recipe_finder_view_model.dart';
import 'package:MicroMinds/src/services/food_database.dart';
import 'package:MicroMinds/src/views/disclaimers/disclaimer_dialog.dart';
import 'package:MicroMinds/src/views/health/body_analysis_screen.dart';
import 'package:MicroMinds/src/views/health/profile_form_screen.dart';
import 'package:MicroMinds/src/views/nutrition.dart';
import 'package:MicroMinds/src/views/plan/plan_screen.dart';
import 'package:MicroMinds/src/views/recipes/recipe_finder_screen.dart';
import 'package:MicroMinds/src/views/scanner/food_search_screen.dart';
import 'package:MicroMinds/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fakes.dart';

void main() {
  late FakeCloudStore store;
  late KitchenViewModel kitchen;
  late HealthViewModel health;
  late FoodDatabase foods;

  setUp(() {
    sqfliteFfiInit();
    SharedPreferences.setMockInitialValues({});
    store = FakeCloudStore();
    kitchen = KitchenViewModel();
    health = HealthViewModel(store: store, ai: fakeAi(planReply()));
    foods = FoodDatabase(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
  });

  Future<void> open(WidgetTester tester, Widget screen) async {
    // A small phone, so overflowing layouts fail the test.
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => health.load('user-1'));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: health),
          ChangeNotifierProvider.value(value: kitchen),
          ChangeNotifierProvider(create: (_) => NavigationViewModel()),
          ChangeNotifierProvider(
            create: (_) => ContentViewModel(store: store, foods: foods),
          ),
          ChangeNotifierProvider(
            create: (_) => RecipeFinderViewModel(
              ai: fakeAi(recipeReply()),
              store: store,
            ),
          ),
        ],
        child: MaterialApp(theme: AppTheme.darkTheme, home: screen),
      ),
    );
    // Lets SQLite, which runs outside the test's fake clock, answer.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final finder = find.text(text).last;
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> fillProfile(WidgetTester tester) async {
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '22');
    await tester.enterText(fields.at(1), '175');
    await tester.enterText(fields.at(2), '90');
    await tester.pumpAndSettle();
  }

  testWidgets('profile form validates, shows BMI and saves', (tester) async {
    await open(tester, const ProfileFormScreen());
    await tester.enterText(find.byType(TextFormField).at(1), '20');
    await tapText(tester, 'Diabetes');
    await tester.dragUntilVisible(
      find.text('Save profile'),
      find.byType(ListView),
      const Offset(0, -200),
    );
    await tapText(tester, 'Save profile');
    expect(store.health, isEmpty);
    await tester.drag(find.byType(ListView), const Offset(0, 1500));
    await tester.pumpAndSettle();
    expect(find.text('Enter 100-230 cm'), findsOneWidget);

    await fillProfile(tester);
    await tester.dragUntilVisible(
      find.text('Save profile'),
      find.byType(ListView),
      const Offset(0, -200),
    );
    expect(find.textContaining('BMI 29.4'), findsOneWidget);
    await tapText(tester, 'Save profile');
    final saved = store.health['user-1']!['profile']! as Map;
    expect(saved['conditions'], ['diabetes']);
    expect(saved['weightKg'], 90);
  });

  testWidgets('plan needs a profile, a disclaimer, then shows 7 days',
      (tester) async {
    await open(tester, const PlanScreen());
    expect(find.text('Create health profile'), findsOneWidget);
    await tapText(tester, 'Create health profile');
    await fillProfile(tester);
    await tester.dragUntilVisible(
      find.text('Save profile'),
      find.byType(ListView).last,
      const Offset(0, -200),
    );
    await tapText(tester, 'Save profile');

    await tapText(tester, 'Generate My Plan');
    expect(find.text('Before your plan'), findsOneWidget);
    await tapText(tester, 'Cancel');
    expect(health.plan, isNull);
    await tapText(tester, 'Generate My Plan');
    await tapText(tester, 'I agree');
    expect(health.plan, isNotNull);
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.text('Mon'), findsOneWidget);
    expect(find.text('Sun'), findsOneWidget);

    await tapText(tester, 'Mon');
    expect(find.text('Monday lunch daal'), findsOneWidget);
    await tester.tap(find.byTooltip('Change lunch'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Chana chaat');
    await tapText(tester, 'Save');
    expect(find.text('Chana chaat'), findsOneWidget);
    expect(health.plan!.days.first.meals['lunch']!.dish, 'Chana chaat');
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('Watch video'), findsWidgets);
  });

  testWidgets('ingredients lead to a recipe, shopping list and rating',
      (tester) async {
    await open(tester, const RecipeFinderScreen());
    expect(find.textContaining('at least 2-3 ingredients'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'chicken, tomato');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tapText(tester, 'Find recipes');
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();
    await tapText(tester, 'Chicken Karahi');
    expect(store.counted, ['Chicken Karahi']);
    await tapText(tester, 'Add to grocery list');
    expect(kitchen.items('grocery'), ['1/2 cup Yogurt', '1 tbsp Ginger']);
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Good suggestion'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.thumb_up), findsOneWidget);
  });

  testWidgets('food search shows nutrition facts', (tester) async {
    await tester.runAsync(() => foods.search(''));
    await open(tester, const FoodSearchScreen());
    await tester.enterText(find.byType(TextField), 'bhindi');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    await tapText(tester, 'Okra (Bhindi)');
    expect(find.text('Protein'), findsOneWidget);
    expect(find.textContaining('kcal per 100 g  •'), findsOneWidget);
  });

  testWidgets('body analysis is for adults only', (tester) async {
    await open(tester, const BodyAnalysisScreen(age: 16));
    expect(find.text('Take photo'), findsNothing);
  });

  testWidgets('photo privacy is explained before the camera opens',
      (tester) async {
    await open(tester, const BodyAnalysisScreen(age: 22));
    await tapText(tester, 'Take photo');
    expect(find.textContaining('will NOT be saved'), findsOneWidget);
    await tapText(tester, 'Cancel');
    expect(find.text('Take photo'), findsOneWidget);
  });

  testWidgets('launch disclaimer appears once', (tester) async {
    await open(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showLaunchDisclaimer(context),
          child: const Text('open'),
        ),
      ),
    );
    await tapText(tester, 'open');
    expect(find.text('Medical disclaimer'), findsOneWidget);
    await tapText(tester, 'I understand');
    await tapText(tester, 'open');
    expect(find.text('Medical disclaimer'), findsNothing);
  });

  testWidgets('nutrition tab opens the plan', (tester) async {
    await open(tester, const NutritionPage());
    await tapText(tester, 'My 7-day diet & exercise plan');
    expect(find.text('My 7-day plan'), findsOneWidget);
  });
}
