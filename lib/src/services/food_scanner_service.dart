import 'dart:io';

import 'package:flutter/services.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

typedef FoodGuess = ({String foodId, double confidence});

/// Runs the custom fruit / vegetable model through ML Kit's image labeler.
class FoodScannerService {
  static const modelAsset = 'assets/models/fruit_veg.tflite';

  /// The model's label for "not a fruit or vegetable".
  static const noFood = 'none';

  ImageLabeler? _labeler;

  Future<void> load() async {
    if (_labeler != null) return;
    // ML Kit needs a real file, so copy the model out of the asset bundle.
    final data = await rootBundle.load(modelAsset);
    final folder = await getApplicationSupportDirectory();
    final file = File(p.join(folder.path, 'fruit_veg.tflite'));
    await file.writeAsBytes(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      flush: true,
    );
    _labeler = ImageLabeler(
      options: LocalLabelerOptions(
        modelPath: file.path,
        confidenceThreshold: .08,
        maxCount: 4,
      ),
    );
  }

  /// Best guess first. Empty when nothing was recognised at all.
  Future<List<FoodGuess>> scan(InputImage image) async {
    final labels = await _labeler?.processImage(image) ?? const [];
    return [
      for (final label in labels)
        (foodId: label.label.trim(), confidence: label.confidence),
    ]..sort((a, b) => b.confidence.compareTo(a.confidence));
  }

  Future<void> close() async {
    final labeler = _labeler;
    _labeler = null;
    await labeler?.close();
  }
}

/// Turns a stream of per-frame guesses into one steady answer: a food is
/// reported only after it leads two frames in a row with enough confidence.
class ScanStabilizer {
  /// See confidence_threshold in ml/results/food_metrics.json.
  static const minConfidence = .4;

  String? _candidate;
  int _streak = 0;

  FoodGuess? add(List<FoodGuess> guesses) {
    final best = guesses.isEmpty ? null : guesses.first;
    if (best == null ||
        best.foodId == FoodScannerService.noFood ||
        best.confidence < minConfidence) {
      reset();
      return null;
    }
    _streak = best.foodId == _candidate ? _streak + 1 : 1;
    _candidate = best.foodId;
    return _streak >= 2 ? best : null;
  }

  void reset() {
    _candidate = null;
    _streak = 0;
  }
}
