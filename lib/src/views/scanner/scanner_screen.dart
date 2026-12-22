import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'package:provider/provider.dart';

import '../../../theme/app_theme.dart';
import '../../models/food_item.dart';
import '../../services/food_scanner_service.dart';
import '../../viewmodels/content_view_model.dart';
import '../disclaimers/disclaimer_dialog.dart';
import 'food_detail_sheet.dart';
import 'food_search_screen.dart';

/// Shows the scanner disclaimer, then opens the camera if it is accepted.
Future<void> openScanner(BuildContext context) async {
  final accepted = await showDisclaimer(
    context,
    title: 'Food scanner',
    text: context.read<ContentViewModel>().content.scanner,
    acceptLabel: 'Open camera',
  );
  if (!accepted || !context.mounted) return;
  await Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => const ScannerScreen()),
  );
}

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen>
    with WidgetsBindingObserver {
  static const _interval = Duration(milliseconds: 350);

  final _scanner = FoodScannerService();
  final _stabilizer = ScanStabilizer();
  CameraController? _camera;
  bool _starting = false;
  bool _processing = false;
  DateTime _lastFrame = DateTime.fromMillisecondsSinceEpoch(0);
  String? _error;

  FoodItem? _item;
  double _confidence = 0;
  List<FoodItem> _alternatives = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_startCamera());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final camera = _camera;
    _camera = null;
    unawaited(camera?.dispose());
    unawaited(_scanner.close());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The permission dialog also makes the app inactive, so wait for a camera.
    if (state == AppLifecycleState.paused && _camera != null) {
      final camera = _camera;
      setState(() => _camera = null);
      unawaited(camera?.dispose());
    } else if (state == AppLifecycleState.resumed && _camera == null) {
      unawaited(_startCamera());
    }
  }

  Future<void> _startCamera() async {
    if (_starting) return;
    _starting = true;
    CameraController? controller;
    try {
      await _scanner.load();
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw CameraException('none', 'No camera was found.');
      }
      controller = CameraController(
        cameras.firstWhere(
          (camera) => camera.lensDirection == CameraLensDirection.back,
          orElse: () => cameras.first,
        ),
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      await controller.startImageStream(_onFrame);
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _camera = controller;
        _error = null;
      });
    } on CameraException catch (error) {
      await controller?.dispose();
      if (!mounted) return;
      setState(
        () => _error = error.code.startsWith('CameraAccess')
            ? 'Camera access is off. Allow it in Android settings, or search '
                'by name below.'
            : 'The camera could not be opened. You can search by name below.',
      );
    } on Object catch (error) {
      debugPrint('Scanner failed to start: $error');
      await controller?.dispose();
      if (mounted) {
        setState(
          () => _error =
              'The scanner could not start. You can search by name below.',
        );
      }
    } finally {
      _starting = false;
    }
  }

  Future<void> _onFrame(CameraImage frame) async {
    final now = DateTime.now();
    // Keep the current result on screen until the user scans again.
    if (_processing ||
        _item != null ||
        !mounted ||
        now.difference(_lastFrame) < _interval) {
      return;
    }
    final image = _toInputImage(frame);
    if (image == null) return;
    _processing = true;
    _lastFrame = now;
    try {
      final content = context.read<ContentViewModel>();
      final guesses = await _scanner.scan(image);
      final steady = _stabilizer.add(guesses);
      if (steady == null) return;
      final item = await content.food(steady.foodId);
      // The admin may have removed this food from the database.
      if (item == null) return;
      final others = [
        for (final guess in guesses.skip(1))
          if (await content.food(guess.foodId) case final other?) other,
      ];
      if (!mounted) return;
      setState(() {
        _item = item;
        _confidence = steady.confidence;
        _alternatives = others;
      });
      content.scanned(item);
    } on Object catch (error) {
      debugPrint('Frame skipped: $error');
    } finally {
      _processing = false;
    }
  }

  InputImage? _toInputImage(CameraImage frame) {
    final camera = _camera;
    if (camera == null || frame.planes.length != 1) return null;
    const degrees = {
      DeviceOrientation.portraitUp: 0,
      DeviceOrientation.landscapeLeft: 90,
      DeviceOrientation.portraitDown: 180,
      DeviceOrientation.landscapeRight: 270,
    };
    final device = degrees[camera.value.deviceOrientation] ?? 0;
    final sensor = camera.description.sensorOrientation;
    final rotation = InputImageRotationValue.fromRawValue(
      camera.description.lensDirection == CameraLensDirection.front
          ? (sensor + device) % 360
          : (sensor - device + 360) % 360,
    );
    if (rotation == null) return null;
    return InputImage.fromBytes(
      bytes: frame.planes.first.bytes,
      metadata: InputImageMetadata(
        size: Size(frame.width.toDouble(), frame.height.toDouble()),
        rotation: rotation,
        format: InputImageFormat.nv21,
        bytesPerRow: frame.planes.first.bytesPerRow,
      ),
    );
  }

  void _scanAgain() {
    _stabilizer.reset();
    setState(() {
      _item = null;
      _alternatives = const [];
    });
  }

  void _correct(FoodItem item) => setState(() {
        _alternatives = [
          for (final other in [_item!, ..._alternatives])
            if (other.id != item.id) other,
        ];
        _item = item;
        _confidence = 0;
      });

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    final item = _item;
    return Scaffold(
      appBar: AppBar(title: const Text('Food scanner')),
      body: Column(
        children: [
          Expanded(
            child: ClipRect(
              child: camera != null
                  ? Center(child: CameraPreview(camera))
                  : Center(
                      child: _error == null
                          ? const CircularProgressIndicator()
                          : Padding(
                              padding: const EdgeInsets.all(28),
                              child: Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white),
                              ),
                            ),
                    ),
            ),
          ),
          Container(
            width: double.infinity,
            color: AppColors.card,
            padding: const EdgeInsets.all(18),
            child: SafeArea(
              top: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (item == null) ...[
                    if (camera != null)
                      const Text(
                        'Point the camera at one fruit or vegetable and hold '
                        'still.',
                        style: TextStyle(color: Colors.white),
                      ),
                  ] else ...[
                    FoodDetails(item: item),
                    const SizedBox(height: 8),
                    Text(
                      _confidence > 0
                          ? '${(_confidence * 100).round()}% sure. Not right?'
                          : 'Corrected by you.',
                      style: AppTheme.bodySmall,
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final other in _alternatives)
                          ActionChip(
                            label: Text(other.name),
                            onPressed: () => _correct(other),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => const FoodSearchScreen(),
                            ),
                          ),
                          icon: const Icon(Icons.search),
                          label: const Text('Search'),
                        ),
                      ),
                      if (item != null) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: _scanAgain,
                            child: const Text('Scan again'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
