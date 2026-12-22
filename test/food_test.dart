import 'dart:convert';
import 'dart:io';

import 'package:MicroMinds/src/models/app_content.dart';
import 'package:MicroMinds/src/models/food_item.dart';
import 'package:MicroMinds/src/services/food_database.dart';
import 'package:MicroMinds/src/services/food_scanner_service.dart';
import 'package:MicroMinds/src/viewmodels/content_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  late FoodDatabase foods;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    foods = FoodDatabase(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
  });
  tearDown(() => foods.close());

  test('bundled values are plausible', () async {
    final all = await foods.search('');
    expect(all.length, inInclusiveRange(50, 80));
    for (final item in all) {
      final energy = 4 * item.carbs + 4 * item.protein + 9 * item.fat;
      expect(item.carbs + item.protein + item.fat, lessThan(100));
      expect(item.fiber, lessThanOrEqualTo(item.carbs), reason: item.name);
      expect(item.calories, closeTo(energy, energy * .4 + 5),
          reason: item.name);
      expect(item.tip, isNotEmpty);
    }
  });

  test('every scanner label is in the database', () async {
    final labels = File('ml/results/food_labels.txt').readAsLinesSync();
    expect(labels.length, inInclusiveRange(31, 60));
    expect(labels, contains(FoodScannerService.noFood));
    for (final label in labels) {
      if (label == FoodScannerService.noFood) continue;
      expect(await foods.byId(label), isNotNull, reason: label);
    }
  });

  test('finds foods by English or Urdu name', () async {
    expect((await foods.search('bhindi')).single.id, 'okra');
    expect((await foods.search('MANGO')).single.id, 'mango');
    expect(await foods.search('%'), isEmpty);
  });

  test('admin changes reach the phone', () async {
    final store = FakeCloudStore()
      ..content = const AppContent(medical: 'New text')
      ..changes = [
        (
          id: 'falsa',
          item: FoodItem.tryParse('falsa', const {
            'name': 'Falsa',
            'category': 'fruit',
            'calories': 72,
            'carbs': 14.7,
            'protein': 1.3,
            'fat': .9,
            'fiber': 1.2,
          }),
          updatedAt: 100,
        ),
        (id: 'apple', item: null, updatedAt: 200),
      ];
    final model = ContentViewModel(store: store, foods: foods);
    await model.start();
    expect(model.content.medical, AppContent.defaultMedical);
    await model.refresh('user-1');
    expect(model.content.medical, 'New text');
    expect((await model.food('falsa'))!.calories, 72);
    expect(await model.food('apple'), isNull);
    expect(await foods.lastSync(), 200);
    expect(store.registered, ['user-1']);

    // The new text is kept for the next offline start.
    final offline =
        ContentViewModel(store: FakeCloudStore()..offline = true, foods: foods);
    await offline.start();
    expect(offline.content.medical, 'New text');
  });

  test('a broken admin entry is ignored', () {
    expect(FoodItem.tryParse('x', const {'name': 'X', 'calories': -1}), isNull);
  });

  test('the scanner answers only when steady and sure', () {
    final scan = ScanStabilizer();
    FoodGuess guess(String id, [double confidence = .9]) =>
        (foodId: id, confidence: confidence);
    expect(scan.add([guess('mango')]), isNull);
    expect(scan.add([guess('peach')]), isNull);
    expect(scan.add([guess('peach')])!.foodId, 'peach');
    scan.reset();
    expect(scan.add([guess('none')]), isNull);
    expect(scan.add([guess('none')]), isNull);
    expect(scan.add([guess('okra', .2)]), isNull);
    expect(scan.add([guess('okra', .2)]), isNull);
  });

  test('database asset is valid JSON with unique ids', () {
    final rows = jsonDecode(
      File('assets/data/foods.json').readAsStringSync(),
    ) as List;
    expect(
        rows.map((row) => (row as Map)['id']).toSet(), hasLength(rows.length));
  });
}
