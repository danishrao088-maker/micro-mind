import 'dart:io';
import 'dart:math';

import 'package:MicroMinds/src/models/health_profile.dart';
import 'package:MicroMinds/src/services/body_analysis_service.dart';
import 'package:MicroMinds/src/services/silhouette.dart';
import 'package:flutter_litert/flutter_litert.dart' show Interpreter;
import 'package:flutter_test/flutter_test.dart';

const width = 200, height = 400;

/// A simple front-view figure: head, torso that narrows to the waist, two legs
/// and arms held away from the body.
List<double> figure({required int waist, int top = 20, int bottom = 380}) {
  final mask = List<double>.filled(width * height, 0);
  void fill(int left, int right, int y) {
    for (var x = left; x < right; x++) {
      mask[y * width + x] = 1;
    }
  }

  for (var y = top; y < bottom; y++) {
    if (y < 75) {
      fill(85, 115, y);
    } else if (y < 110) {
      fill(100 - 45, 100 + 45, y);
    } else if (y < 210) {
      final half = y > 145 && y < 185 ? waist ~/ 2 : 32;
      fill(100 - half, 100 + half, y);
      fill(20, 32, y);
      fill(168, 180, y);
    } else {
      fill(66, 97, y);
      fill(103, 134, y);
    }
  }
  return mask;
}

const landmarks = BodyLandmarks(
  leftShoulder: Point(135, 85),
  rightShoulder: Point(65, 85),
  leftHip: Point(118, 200),
  rightHip: Point(82, 200),
);

List<double> measure(List<double> mask) => silhouetteRatios(
      mask: mask,
      width: width,
      height: height,
      landmarks: landmarks,
    );

void main() {
  test('measures the body without the arms', () {
    final ratios = measure(figure(waist: 60));
    expect(ratios[0], closeTo(60 / 360, .01));
    expect(ratios[2], closeTo(90 / 360, .01));
    expect(ratios[3], closeTo(60 / 90, .02));
  });

  test('asks for a new photo when the body is cut off', () {
    expect(
      () => measure(figure(waist: 60, top: 0)),
      throwsA(isA<BodyPhotoException>()),
    );
    expect(
      () => measure(List.filled(width * height, 0)),
      throwsA(isA<BodyPhotoException>()),
    );
  });

  test('the bundled model runs and reacts to waist size', () {
    final interpreter =
        Interpreter.fromFile(File(BodyAnalysisService.modelAsset));
    addTearDown(interpreter.close);
    BodyType classify(double waist) => BodyAnalysisService.classify(
          interpreter,
          [waist, .20, .27, waist / .27],
        ).type;
    expect(classify(.14), BodyType.underweight);
    expect(classify(.23), BodyType.overweight);
  });
}
