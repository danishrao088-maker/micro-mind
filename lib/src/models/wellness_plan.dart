const weekDays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const mealSlots = ['breakfast', 'lunch', 'dinner', 'snack'];

class PlannedMeal {
  const PlannedMeal({required this.dish, required this.calories});

  final String dish;

  /// Approximate; 0 when the user typed their own meal.
  final int calories;

  Map<String, Object?> toJson() => {'dish': dish, 'kcal': calories};

  static PlannedMeal? tryParse(Object? json) {
    if (json is! Map || json['dish'] is! String) return null;
    final dish = (json['dish'] as String).trim();
    if (dish.isEmpty) return null;
    final calories = json['kcal'];
    return PlannedMeal(
      dish: dish,
      calories: calories is num ? calories.round().clamp(0, 5000) : 0,
    );
  }
}

class PlannedExercise {
  const PlannedExercise({
    required this.name,
    required this.amount,
    required this.instructions,
    required this.videoId,
  });

  final String name;

  /// Reps and sets, or a duration.
  final String amount;
  final String instructions;
  final String videoId;

  Uri get videoUrl => Uri.https('www.youtube.com', '/watch', {'v': videoId});

  Map<String, Object?> toJson() => {
        'name': name,
        'amount': amount,
        'instructions': instructions,
        'videoId': videoId,
      };

  static PlannedExercise? tryParse(Object? json) {
    if (json is! Map || json['name'] is! String) return null;
    return PlannedExercise(
      name: json['name'] as String,
      amount: json['amount']?.toString() ?? '',
      instructions: json['instructions']?.toString() ?? '',
      videoId: json['videoId']?.toString() ?? '',
    );
  }
}

class PlanDay {
  const PlanDay({
    required this.name,
    required this.meals,
    required this.exercises,
  });

  final String name;
  final Map<String, PlannedMeal> meals;
  final List<PlannedExercise> exercises;

  int get calories =>
      meals.values.fold(0, (total, meal) => total + meal.calories);

  PlanDay withMeal(String slot, PlannedMeal meal) => PlanDay(
        name: name,
        meals: {...meals, slot: meal},
        exercises: exercises,
      );

  Map<String, Object?> toJson() => {
        'name': name,
        'meals': meals.map((slot, meal) => MapEntry(slot, meal.toJson())),
        'exercises': exercises.map((exercise) => exercise.toJson()).toList(),
      };
}

/// A full week of meals and exercise.
class WellnessPlan {
  const WellnessPlan({
    required this.createdAt,
    required this.calorieTarget,
    required this.days,
  });

  final DateTime createdAt;
  final int calorieTarget;
  final List<PlanDay> days;

  WellnessPlan withMeal(int day, String slot, PlannedMeal meal) => WellnessPlan(
        createdAt: createdAt,
        calorieTarget: calorieTarget,
        days: [
          for (var index = 0; index < days.length; index++)
            index == day ? days[index].withMeal(slot, meal) : days[index],
        ],
      );

  Map<String, Object?> toJson() => {
        'createdAt': createdAt.toIso8601String(),
        'calorieTarget': calorieTarget,
        'days': days.map((day) => day.toJson()).toList(),
      };

  static WellnessPlan? tryParse(Map<String, Object?>? json) {
    final rawDays = json?['days'];
    final createdAt = DateTime.tryParse(json?['createdAt']?.toString() ?? '');
    if (rawDays is! List || rawDays.length != 7 || createdAt == null) {
      return null;
    }
    final days = <PlanDay>[];
    for (final raw in rawDays) {
      if (raw is! Map || raw['meals'] is! Map) return null;
      final exercises = raw['exercises'];
      days.add(
        PlanDay(
          name: raw['name']?.toString() ?? '',
          meals: parseMeals(raw['meals'] as Map),
          exercises: [
            if (exercises is List)
              for (final item in exercises)
                if (PlannedExercise.tryParse(item) case final exercise?)
                  exercise,
          ],
        ),
      );
    }
    return WellnessPlan(
      createdAt: createdAt,
      calorieTarget: (json?['calorieTarget'] as num?)?.round() ?? 0,
      days: days,
    );
  }

  static Map<String, PlannedMeal> parseMeals(Map<Object?, Object?> json) => {
        for (final slot in mealSlots)
          if (PlannedMeal.tryParse(json[slot]) case final meal?) slot: meal,
      };
}
