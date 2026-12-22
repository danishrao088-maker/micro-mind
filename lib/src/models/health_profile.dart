enum FitnessGoal {
  loseWeight('Lose Weight'),
  gainWeight('Gain Weight'),
  stayFit('Stay Fit');

  const FitnessGoal(this.label);
  final String label;
}

enum MedicalCondition {
  diabetes('Diabetes'),
  highBloodPressure('High Blood Pressure'),
  heartCondition('Heart Condition'),
  kidneyDisease('Kidney Disease'),
  thyroid('Thyroid');

  const MedicalCondition(this.label);
  final String label;
}

enum BodyType {
  underweight('Underweight'),
  normal('Normal'),
  overweight('Overweight');

  const BodyType(this.label);
  final String label;
}

class HealthProfile {
  const HealthProfile({
    required this.age,
    required this.heightCm,
    required this.weightKg,
    required this.goal,
    this.conditions = const {},
    this.photoBodyType,
  });

  static const minAge = 13, maxAge = 100;
  static const minHeight = 100.0, maxHeight = 230.0;
  static const minWeight = 25.0, maxWeight = 300.0;

  final int age;
  final double heightCm;
  final double weightKg;
  final FitnessGoal goal;
  final Set<MedicalCondition> conditions;

  /// Body type confirmed by the user after the photo analysis. When null, the
  /// body type comes from BMI.
  final BodyType? photoBodyType;

  double get bmi => weightKg / ((heightCm / 100) * (heightCm / 100));

  BodyType get bmiBodyType => bmi < 18.5
      ? BodyType.underweight
      : bmi < 25
          ? BodyType.normal
          : BodyType.overweight;

  BodyType get bodyType => photoBodyType ?? bmiBodyType;

  bool get isAdult => age >= 18;

  /// The goal the plan is built for. Weight loss is never planned for someone
  /// who is underweight or still growing.
  FitnessGoal get safeGoal => goal == FitnessGoal.loseWeight &&
          (!isAdult ||
              bmiBodyType == BodyType.underweight ||
              bodyType == BodyType.underweight)
      ? FitnessGoal.stayFit
      : goal;

  /// Daily calorie target: Mifflin-St Jeor (averaged over sex, which the app
  /// does not ask for) x light activity, adjusted for the goal.
  int get calorieTarget {
    final resting = 10 * weightKg + 6.25 * heightCm - 5 * age - 78;
    final maintenance = resting * 1.375;
    final target = switch (safeGoal) {
      FitnessGoal.loseWeight => maintenance - 400,
      FitnessGoal.gainWeight => maintenance + 300,
      FitnessGoal.stayFit => maintenance,
    };
    return (target.clamp(1400, 3500) / 50).round() * 50;
  }

  String get conditionsLabel => conditions.isEmpty
      ? 'None'
      : conditions.map((condition) => condition.label).join(', ');

  HealthProfile withPhotoBodyType(BodyType? type) => HealthProfile(
        age: age,
        heightCm: heightCm,
        weightKg: weightKg,
        goal: goal,
        conditions: conditions,
        photoBodyType: type,
      );

  Map<String, Object?> toJson() => {
        'age': age,
        'heightCm': heightCm,
        'weightKg': weightKg,
        'goal': goal.name,
        'conditions': conditions.map((condition) => condition.name).toList(),
        'photoBodyType': photoBodyType?.name,
      };

  static HealthProfile? tryParse(Map<String, Object?>? json) {
    if (json == null) return null;
    final age = json['age'], height = json['heightCm'];
    final weight = json['weightKg'], conditions = json['conditions'];
    final goal = FitnessGoal.values.asNameMap()[json['goal']];
    if (age is! num || height is! num || weight is! num || goal == null) {
      return null;
    }
    if (height <= 0 || weight <= 0) return null;
    return HealthProfile(
      age: age.toInt(),
      heightCm: height.toDouble(),
      weightKg: weight.toDouble(),
      goal: goal,
      conditions: {
        if (conditions is List)
          for (final name in conditions)
            if (MedicalCondition.values.asNameMap()[name] case final value?)
              value,
      },
      photoBodyType: BodyType.values.asNameMap()[json['photoBodyType']],
    );
  }
}
