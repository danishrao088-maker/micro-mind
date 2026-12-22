import 'dart:io';
import 'dart:math';

import 'package:flutter_litert/flutter_litert.dart' show Interpreter;
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:google_mlkit_selfie_segmentation/google_mlkit_selfie_segmentation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/health_profile.dart';
import 'silhouette.dart';

typedef BodyTypeResult = ({BodyType type, double confidence});

/// Classifies body type from a full-body photo, entirely on the phone.
///
/// ML Kit finds the body outline, [silhouetteRatios] measures it, and the
/// custom TensorFlow Lite model classifies the measurements. The photo is
/// never uploaded and every copy the app made is deleted before returning.
class BodyAnalysisService {
  static const modelAsset = 'assets/models/body_type.tflite';

  final _picker = ImagePicker();

  /// Returns null when the user closes the camera or gallery.
  Future<BodyTypeResult?> analyse(ImageSource source) async {
    try {
      final photo = await _picker.pickImage(
        source: source,
        maxWidth: 640,
        maxHeight: 640,
        requestFullMetadata: false,
      );
      if (photo == null) return null;
      return await _analyseFile(photo.path);
    } finally {
      await deletePhotos();
    }
  }

  /// Deletes every picture in the app's temporary folder, including a photo
  /// left behind if Android closed the app while the camera was open.
  Future<void> deletePhotos() async {
    const extensions = {'.jpg', '.jpeg', '.png', '.webp', '.heic', '.heif'};
    final folder = await getTemporaryDirectory();
    await for (final entry
        in folder.list(recursive: true).handleError((Object _) {})) {
      if (entry is File &&
          extensions.contains(p.extension(entry.path).toLowerCase())) {
        await entry.delete();
      }
    }
  }

  Future<BodyTypeResult> _analyseFile(String path) async {
    final image = InputImage.fromFilePath(path);
    final poseDetector = PoseDetector(
      options: PoseDetectorOptions(mode: PoseDetectionMode.single),
    );
    final segmenter = SelfieSegmenter(mode: SegmenterMode.single);
    final List<double> ratios;
    try {
      final poses = await poseDetector.processImage(image);
      final mask = await segmenter.processImage(image);
      if (poses.isEmpty || mask == null) {
        throw const BodyPhotoException(
          'No person was found. Use a clear, full-body photo.',
        );
      }
      final landmarks = poses.first.landmarks;
      Point<double> point(PoseLandmarkType type) {
        final landmark = landmarks[type];
        if (landmark == null || landmark.likelihood < .5) {
          throw const BodyPhotoException(
            'Your whole body must be visible, from head to feet, facing the '
            'camera.',
          );
        }
        return Point(landmark.x, landmark.y);
      }

      point(PoseLandmarkType.nose);
      point(PoseLandmarkType.leftAnkle);
      point(PoseLandmarkType.rightAnkle);
      // The mask has the size of the photo, so both share one coordinate space.
      ratios = silhouetteRatios(
        mask: mask.confidences,
        width: mask.width,
        height: mask.height,
        landmarks: BodyLandmarks(
          leftShoulder: point(PoseLandmarkType.leftShoulder),
          rightShoulder: point(PoseLandmarkType.rightShoulder),
          leftHip: point(PoseLandmarkType.leftHip),
          rightHip: point(PoseLandmarkType.rightHip),
        ),
      );
    } finally {
      await poseDetector.close();
      await segmenter.close();
    }

    final interpreter = await Interpreter.fromAsset(modelAsset);
    try {
      return classify(interpreter, ratios);
    } finally {
      interpreter.close();
    }
  }

  static BodyTypeResult classify(Interpreter interpreter, List<double> ratios) {
    final output = [List<double>.filled(BodyType.values.length, 0)];
    interpreter.run([ratios], output);
    final scores = output.first;
    final confidence = scores.reduce(max);
    return (
      type: BodyType.values[scores.indexOf(confidence)],
      confidence: confidence,
    );
  }
}
