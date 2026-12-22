import 'package:MicroMinds/src/models/health_profile.dart';
import 'package:MicroMinds/src/models/wellness_plan.dart';
import 'package:MicroMinds/src/services/exercise_planner.dart';
import 'package:MicroMinds/src/viewmodels/health_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

HealthProfile profile({
  int age = 22,
  double weight = 70,
  FitnessGoal goal = FitnessGoal.loseWeight,
  Set<MedicalCondition> conditions = const {},
  BodyType? photo,
}) =>
    HealthProfile(
      age: age,
      heightCm: 175,
      weightKg: weight,
      goal: goal,
      conditions: conditions,
      photoBodyType: photo,
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('HealthProfile', () {
    test('calculates BMI and its body type', () {
      expect(profile().bmi, closeTo(22.86, .01));
      expect(profile(weight: 50).bodyType, BodyType.underweight);
      expect(profile().bodyType, BodyType.normal);
      expect(profile(weight: 90).bodyType, BodyType.overweight);
      expect(profile(photo: BodyType.overweight).bodyType, BodyType.overweight);
    });

    test('never plans weight loss for underweight or growing users', () {
      expect(profile(weight: 90).safeGoal, FitnessGoal.loseWeight);
      expect(profile(weight: 50).safeGoal, FitnessGoal.stayFit);
      expect(
        profile(weight: 50, photo: BodyType.overweight).safeGoal,
        FitnessGoal.stayFit,
      );
      expect(profile(age: 15, weight: 90).safeGoal, FitnessGoal.stayFit);
    });

    test('survives saving and rejects broken data', () {
      final saved = profile(
        conditions: {MedicalCondition.diabetes, MedicalCondition.thyroid},
        photo: BodyType.normal,
      );
      expect(HealthProfile.tryParse(saved.toJson())!.toJson(), saved.toJson());
      expect(HealthProfile.tryParse({'age': 'x'}), isNull);
    });
  });

  group('ExercisePlanner', () {
    String text(HealthProfile value) => ExercisePlanner.week(value)
        .expand((day) => day.map((exercise) => exercise.name))
        .join(',');

    test('covers 7 days with an amount and a video for every exercise', () {
      for (final weight in [50.0, 70.0, 90.0]) {
        final week = ExercisePlanner.week(profile(weight: weight));
        expect(week, hasLength(7));
        for (final exercise in week.expand((day) => day)) {
          expect(exercise.amount, isNotEmpty);
          expect(exercise.videoId, hasLength(11));
        }
      }
    });

    test('matches body type and avoids strain for heart conditions', () {
      expect(text(profile(weight: 90)), contains('Cycling'));
      expect(text(profile(weight: 50)), contains('Push-ups'));
      expect(text(profile(weight: 50)), isNot(contains('Cycling')));
      final gentle = text(
        profile(conditions: {MedicalCondition.heartCondition}),
      );
      expect(gentle, isNot(contains('Plank')));
      expect(gentle, isNot(contains('jog')));
    });
  });

  group('HealthViewModel', () {
    test('saves a profile, generates a plan and keeps corrections', () async {
      final store = FakeCloudStore();
      final requests = <Map<String, dynamic>>[];
      final model = HealthViewModel(
        store: store,
        ai: fakeAi(planReply(), requests: requests),
      );
      await model.load('user-1');
      expect(model.needsProfile, isTrue);

      await model.saveProfile(
        profile(conditions: {MedicalCondition.diabetes}),
      );
      expect(model.needsProfile, isFalse);
      await model.generatePlan(dietaryPreferences: ['no beef']);
      expect(model.error, isNull);
      expect(model.plan!.days.map((day) => day.name), weekDays);
      expect(model.plan!.days.first.calories, 1800);

      final prompt = requests.single['messages'].toString();
      expect(prompt, contains('Diabetes'));
      expect(prompt, contains('no beef'));
      expect(prompt, isNot(contains('user-1')));

      await model.correctMeal(0, 'lunch', ' Aloo gobi ');
      expect(model.plan!.days.first.meals['lunch']!.dish, 'Aloo gobi');

      final reopened = HealthViewModel(store: store, ai: fakeAi(null));
      await reopened.load('user-1');
      expect(reopened.plan!.days.first.meals['lunch']!.dish, 'Aloo gobi');

      await reopened.deleteHealthData();
      expect(store.health, isEmpty);
      expect(reopened.profile, isNull);
      expect(
        (await SharedPreferences.getInstance()).getString('health_user-1'),
        isNull,
      );
    });

    test('works offline from the saved copy', () async {
      final store = FakeCloudStore();
      final model = HealthViewModel(store: store, ai: fakeAi(null));
      await model.load('user-1');
      await model.saveProfile(profile());
      store.offline = true;
      final reopened = HealthViewModel(store: store, ai: fakeAi(null));
      await reopened.load('user-1');
      expect(reopened.profile!.age, 22);
      await reopened.load('user-2');
      expect(reopened.profile, isNull);
      expect(reopened.error, isNotNull);
      expect(reopened.needsProfile, isFalse);
    });

    test('reports an incomplete AI plan and keeps the old one', () async {
      final store = FakeCloudStore();
      final good = HealthViewModel(store: store, ai: fakeAi(planReply()));
      await good.load('user-1');
      await good.saveProfile(profile());
      await good.generatePlan();
      final bad = HealthViewModel(
        store: store,
        ai: fakeAi(planReply()..remove('sunday')),
      );
      await bad.load('user-1');
      await bad.generatePlan();
      expect(bad.error, contains('incomplete'));
      expect(bad.isGenerating, isFalse);
      expect(bad.plan, isNotNull);
    });
  });
}
