import 'dart:math';

/// Raised with a message the user can act on, e.g. "step back".
class BodyPhotoException implements Exception {
  const BodyPhotoException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Body landmarks in mask pixels.
class BodyLandmarks {
  const BodyLandmarks({
    required this.leftShoulder,
    required this.rightShoulder,
    required this.leftHip,
    required this.rightHip,
  });

  final Point<double> leftShoulder;
  final Point<double> rightShoulder;
  final Point<double> leftHip;
  final Point<double> rightHip;
}

/// Measures a front-view person mask and returns the four ratios the body-type
/// model was trained on: waist/height, hip/height, shoulder/height and
/// waist/shoulder (see ml/train_body_model.py).
List<double> silhouetteRatios({
  required List<double> mask,
  required int width,
  required int height,
  required BodyLandmarks landmarks,
}) {
  bool isBody(int x, int y) => mask[y * width + x] > .5;

  final shoulderY = (landmarks.leftShoulder.y + landmarks.rightShoulder.y) / 2;
  final hipY = (landmarks.leftHip.y + landmarks.rightHip.y) / 2;
  final shoulderX = (landmarks.leftShoulder.x + landmarks.rightShoulder.x) / 2;
  final hipX = (landmarks.leftHip.x + landmarks.rightHip.x) / 2;
  final torso = hipY - shoulderY;
  if (torso < height * .1) {
    throw const BodyPhotoException(
      'Stand upright facing the camera and try again.',
    );
  }

  /// Width of the body part that contains the spine line at row [y]. Arms held
  /// away from the body are separate runs, so they are not counted.
  int runWidth(int y) {
    if (y < 0 || y >= height) return 0;
    final spine = shoulderX + (hipX - shoulderX) * (y - shoulderY) / torso;
    final center = spine.round().clamp(0, width - 1);
    // Below the hips the spine line can fall between the legs.
    int? start;
    for (var offset = 0; offset <= width ~/ 20 && start == null; offset++) {
      for (final x in [center - offset, center + offset]) {
        if (x >= 0 && x < width && isBody(x, y)) start = x;
      }
    }
    if (start == null) return 0;
    var left = start, right = start;
    while (left > 0 && isBody(left - 1, y)) {
      left--;
    }
    while (right < width - 1 && isBody(right + 1, y)) {
      right++;
    }
    return right - left + 1;
  }

  List<int> widths(double from, double to) => [
        for (var y = (shoulderY + torso * from).round();
            y <= (shoulderY + torso * to).round();
            y++)
          runWidth(y),
      ];

  // A row counts as body when a few pixels are set, so stray noise is ignored.
  bool rowHasBody(int y) {
    var count = 0;
    for (var x = 0; x < width; x++) {
      if (isBody(x, y) && ++count >= 3) return true;
    }
    return false;
  }

  var top = shoulderY.round().clamp(0, height - 1);
  while (top > 0 && rowHasBody(top - 1)) {
    top--;
  }
  var bottom = hipY.round().clamp(0, height - 1);
  while (bottom < height - 1 && rowHasBody(bottom + 1)) {
    bottom++;
  }
  if (top == 0 || bottom == height - 1) {
    throw const BodyPhotoException(
      'Your whole body must be visible, from head to feet. Step back and try '
      'again.',
    );
  }

  final stature = bottom - top + 1;
  final shoulder = widths(0, .25).reduce(max);
  final waistRows = widths(.68, .80)..sort();
  final waist = waistRows[waistRows.length ~/ 2];
  final hip = widths(.95, 1.12).reduce(max);
  if (shoulder == 0 || waist == 0 || hip == 0) {
    throw const BodyPhotoException(
      'Your outline was not clear. Use a plain background and good light.',
    );
  }
  if (waist > shoulder * 1.15) {
    throw const BodyPhotoException(
      'Hold your arms slightly away from your body and try again.',
    );
  }
  return [
    waist / stature,
    hip / stature,
    shoulder / stature,
    waist / shoulder,
  ];
}
