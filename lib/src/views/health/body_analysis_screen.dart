import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../theme/app_theme.dart';
import '../../models/health_profile.dart';
import '../../services/body_analysis_service.dart';
import '../../services/silhouette.dart';
import '../../viewmodels/content_view_model.dart';
import '../disclaimers/disclaimer_dialog.dart';

/// Photo-based body type. Pops with the type the user confirmed or corrected.
class BodyAnalysisScreen extends StatefulWidget {
  const BodyAnalysisScreen({required this.age, this.bmiProfile, super.key});

  final int age;

  /// When given, the BMI result is shown next to the photo result.
  final HealthProfile? bmiProfile;

  @override
  State<BodyAnalysisScreen> createState() => _BodyAnalysisScreenState();
}

class _BodyAnalysisScreenState extends State<BodyAnalysisScreen> {
  final _service = BodyAnalysisService();
  bool _busy = false;
  String? _error;
  BodyTypeResult? _result;
  BodyType? _selected;

  @override
  void initState() {
    super.initState();
    // Clears a photo left behind if Android closed the app mid-capture.
    unawaited(_service.deletePhotos().catchError((Object _) {}));
  }

  Future<void> _start(ImageSource source) async {
    final content = context.read<ContentViewModel>().content;
    final accepted = await showDisclaimer(
      context,
      title: 'Your photo is private',
      text: content.photo,
      detail: 'The analysis runs on this phone; the photo is never uploaded. '
          'The result is an estimate, not a medical measurement. A picture you '
          'choose from the gallery stays in your gallery.',
      acceptLabel: 'Continue',
    );
    if (!accepted || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await _service.analyse(source);
      if (!mounted) return;
      setState(() {
        _result = result;
        _selected = result?.type;
      });
    } on BodyPhotoException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(
        () => _error = error.code.contains('denied')
            ? 'Allow camera or photo access in Android settings to use this.'
            : 'The photo could not be analysed. Please try another one.',
      );
    } on Object catch (error) {
      debugPrint('Body analysis failed: $error');
      if (mounted) {
        setState(
          () => _error =
              'The photo could not be analysed. Please try another one.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return Scaffold(
      appBar: AppBar(title: const Text('AI body analysis')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: widget.age < 18
            ? const [
                Text(
                  'Photo analysis is only for adults (18+). Your plan will use '
                  'the height and weight you entered.',
                  style: TextStyle(color: Colors.white),
                ),
              ]
            : [
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'For a good result:\n'
                      '•  Stand straight, facing the camera\n'
                      '•  Show your whole body, head to feet\n'
                      '•  Hold your arms slightly away from your body\n'
                      '•  Wear fitted clothes, with a plain background',
                      style: TextStyle(color: Colors.white, height: 1.7),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (_busy)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Column(
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 14),
                        Text('Analysing on your phone...'),
                      ],
                    ),
                  )
                else ...[
                  FilledButton.icon(
                    onPressed: () => _start(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Take photo'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => _start(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Choose from gallery'),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(_error!, style: const TextStyle(color: AppColors.pink)),
                ],
                if (result != null) ...[
                  const SizedBox(height: 22),
                  Text(
                    'AI estimate: ${result.type.label} '
                    '(${(result.confidence * 100).round()}%)',
                    style: AppTheme.headingSmall,
                  ),
                  if (widget.bmiProfile case final profile?)
                    Text(
                      'Your BMI ${profile.bmi.toStringAsFixed(1)} suggests: '
                      '${profile.bmiBodyType.label}',
                    ),
                  const SizedBox(height: 4),
                  const Text('Photo deleted.',
                      style: TextStyle(color: AppColors.green)),
                  const SizedBox(height: 16),
                  const Text(
                    'Not right? Choose the correct one:',
                    style: TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final type in BodyType.values)
                        ChoiceChip(
                          label: Text(type.label),
                          selected: _selected == type,
                          onSelected: (_) => setState(() => _selected = type),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, _selected),
                    child: const Text('Use this body type'),
                  ),
                ],
              ],
      ),
    );
  }
}
