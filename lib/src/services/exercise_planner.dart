import '../models/health_profile.dart';
import '../models/wellness_plan.dart';

/// Builds the week's exercise from the user's body type: cardio when
/// overweight, strength when underweight, a mix when normal. Runs offline.
class ExercisePlanner {
  const ExercisePlanner._();

  static const _walk = (
    'Brisk walk',
    'Walk tall with relaxed shoulders. You should be able to talk, not sing.',
    'zXGVd6IL6aA'
  );
  static const _jog = (
    'Light jog',
    'Warm up by walking 5 minutes. Land softly with short, quick steps.',
    'K6I24WgiiPw'
  );
  static const _cycle = (
    'Cycling',
    'Set the saddle so your knee stays slightly bent. Keep an easy, steady pace.',
    'jh5Zv6Dcn6k'
  );
  static const _pushUp = (
    'Push-ups',
    'Keep your body in one straight line. Drop to your knees if it is too hard.',
    'IODxDxX7oi4'
  );
  static const _squat = (
    'Squats',
    'Feet shoulder-width apart. Push your hips back and keep your heels down.',
    'P-yaD24bUE8'
  );
  static const _lunge = (
    'Lunges',
    'Step forward and lower until both knees bend about 90 degrees.',
    'wrwwXE_x-pQ'
  );
  static const _plank = (
    'Plank',
    'Elbows under shoulders, body straight. Keep breathing; stop if your back sags.',
    'pvIjsG5Svck'
  );
  static const _bridge = (
    'Glute bridge',
    'Lie on your back, feet flat. Lift your hips and squeeze at the top.',
    'wPM8icPu6H8'
  );
  static const _stretch = (
    'Full-body stretch',
    'Hold each stretch 20-30 seconds without bouncing. Never push into pain.',
    'COO2S7lPBzA'
  );

  static List<List<PlannedExercise>> week(HealthProfile profile) {
    final gentle = profile.age >= 60 ||
        profile.conditions.contains(MedicalCondition.heartCondition) ||
        profile.conditions.contains(MedicalCondition.highBloodPressure) ||
        profile.conditions.contains(MedicalCondition.kidneyDisease);
    // Long holds raise blood pressure, and jogging is high impact.
    final jog = gentle ? _walk : _jog;
    final core = gentle ? _bridge : _plank;
    final reps = gentle ? '2 sets of 8 reps' : '3 sets of 10 reps';
    final coreAmount = gentle ? reps : '3 holds of 20 seconds';
    String minutes(int value) => '${gentle ? value * 2 ~/ 3 : value} minutes';

    PlannedExercise make((String, String, String) exercise, String amount) =>
        PlannedExercise(
          name: exercise.$1,
          amount: amount,
          instructions: exercise.$2,
          videoId: exercise.$3,
        );
    final rest = [
      make(_stretch, '10 minutes'),
      make(_walk, '15 minutes, easy')
    ];

    return switch (profile.bodyType) {
      BodyType.overweight => [
          [make(_walk, minutes(30))],
          [make(_cycle, minutes(30))],
          [make(jog, minutes(20)), make(_stretch, '10 minutes')],
          [make(_walk, minutes(40))],
          [make(_cycle, minutes(30)), make(_squat, reps)],
          [make(jog, minutes(20)), make(_stretch, '10 minutes')],
          rest,
        ],
      BodyType.underweight => [
          [make(_pushUp, reps), make(_squat, reps)],
          [make(_lunge, '$reps each leg'), make(core, coreAmount)],
          rest,
          [make(_pushUp, reps), make(_bridge, reps)],
          [make(_squat, reps), make(_lunge, '$reps each leg')],
          [make(_pushUp, reps), make(core, coreAmount)],
          rest,
        ],
      BodyType.normal => [
          [make(_walk, minutes(30)), make(_pushUp, reps)],
          [make(_squat, reps), make(core, coreAmount)],
          [make(jog, minutes(20))],
          [make(_lunge, '$reps each leg'), make(_pushUp, reps)],
          [make(_cycle, minutes(30))],
          [make(_squat, reps), make(_bridge, reps), make(core, coreAmount)],
          rest,
        ],
    };
  }
}
