import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../theme/app_theme.dart';
import '../../models/health_profile.dart';
import '../../viewmodels/health_view_model.dart';
import 'body_analysis_screen.dart';

/// Create or edit the health profile. BMI updates while typing.
class ProfileFormScreen extends StatefulWidget {
  const ProfileFormScreen({super.key});

  @override
  State<ProfileFormScreen> createState() => _ProfileFormScreenState();
}

class _ProfileFormScreenState extends State<ProfileFormScreen> {
  final _form = GlobalKey<FormState>();
  final _age = TextEditingController();
  final _height = TextEditingController();
  final _weight = TextEditingController();
  FitnessGoal _goal = FitnessGoal.stayFit;
  Set<MedicalCondition> _conditions = {};
  BodyType? _photoBodyType;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final profile = context.read<HealthViewModel>().profile;
    if (profile == null) return;
    String number(double value) =>
        value == value.roundToDouble() ? '${value.round()}' : '$value';
    _age.text = '${profile.age}';
    _height.text = number(profile.heightCm);
    _weight.text = number(profile.weightKg);
    _goal = profile.goal;
    _conditions = {...profile.conditions};
    _photoBodyType = profile.photoBodyType;
  }

  @override
  void dispose() {
    _age.dispose();
    _height.dispose();
    _weight.dispose();
    super.dispose();
  }

  static double? _parse(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  static String? _check(String? text, num min, num max, String unit) {
    final value = _parse(text ?? '');
    return value == null || value < min || value > max
        ? 'Enter ${min.round()}-${max.round()} $unit'
        : null;
  }

  /// The profile as typed so far, or null while something is missing.
  HealthProfile? get _draft {
    final age = int.tryParse(_age.text.trim());
    final height = _parse(_height.text), weight = _parse(_weight.text);
    if (age == null ||
        height == null ||
        weight == null ||
        height < HealthProfile.minHeight ||
        height > HealthProfile.maxHeight ||
        weight < HealthProfile.minWeight ||
        weight > HealthProfile.maxWeight) {
      return null;
    }
    return HealthProfile(
      age: age,
      heightCm: height,
      weightKg: weight,
      goal: _goal,
      conditions: _conditions,
      photoBodyType: _photoBodyType,
    );
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate() || _saving) return;
    final profile = _draft;
    if (profile == null) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await context.read<HealthViewModel>().saveProfile(profile);
      messenger.showSnackBar(
        const SnackBar(content: Text('Health profile saved.')),
      );
      navigator.pop();
    } on Object catch (error) {
      debugPrint('Profile not saved: $error');
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Could not save your profile. Check your connection and try again.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _analysePhoto() async {
    final age = int.tryParse(_age.text.trim());
    if (age == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter your age first.')),
      );
      return;
    }
    final type = await Navigator.push<BodyType>(
      context,
      MaterialPageRoute(
        builder: (_) => BodyAnalysisScreen(age: age, bmiProfile: _draft),
      ),
    );
    if (type != null && mounted) setState(() => _photoBodyType = type);
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    return Scaffold(
      appBar: AppBar(title: const Text('Health profile')),
      body: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            const Text(
              'Used to build your diet and exercise plan. Only you can see it.',
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 18),
            _numberField(
              _age,
              'Age (years)',
              Icons.cake_outlined,
              HealthProfile.minAge,
              HealthProfile.maxAge,
              'years',
              whole: true,
            ),
            _numberField(
              _height,
              'Height (cm)',
              Icons.height,
              HealthProfile.minHeight,
              HealthProfile.maxHeight,
              'cm',
            ),
            _numberField(
              _weight,
              'Weight (kg)',
              Icons.monitor_weight_outlined,
              HealthProfile.minWeight,
              HealthProfile.maxWeight,
              'kg',
            ),
            const SizedBox(height: 6),
            const _Heading('Fitness goal'),
            Wrap(
              spacing: 8,
              children: [
                for (final goal in FitnessGoal.values)
                  ChoiceChip(
                    label: Text(goal.label),
                    selected: _goal == goal,
                    onSelected: (_) => setState(() => _goal = goal),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            const _Heading('Medical conditions'),
            Wrap(
              spacing: 8,
              children: [
                FilterChip(
                  label: const Text('None'),
                  selected: _conditions.isEmpty,
                  onSelected: (_) => setState(() => _conditions = {}),
                ),
                for (final condition in MedicalCondition.values)
                  FilterChip(
                    label: Text(condition.label),
                    selected: _conditions.contains(condition),
                    onSelected: (selected) => setState(
                      () => selected
                          ? _conditions.add(condition)
                          : _conditions.remove(condition),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      draft == null
                          ? 'BMI appears here once height and weight are filled in.'
                          : 'BMI ${draft.bmi.toStringAsFixed(1)}'
                              '${draft.isAdult ? '  •  ${draft.bmiBodyType.label}' : ''}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (draft != null && !draft.isAdult)
                      const Text(
                        'BMI groups are for adults. Ask a doctor about healthy '
                        'weight under 18.',
                      ),
                    const Divider(height: 26),
                    Text(
                      _photoBodyType == null
                          ? 'Body type from photo: not used'
                          : 'Body type from photo: ${_photoBodyType!.label}',
                      style: const TextStyle(color: Colors.white),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _analysePhoto,
                          icon: const Icon(Icons.accessibility_new),
                          label: const Text('Analyse photo'),
                        ),
                        if (_photoBodyType != null)
                          TextButton(
                            onPressed: () =>
                                setState(() => _photoBodyType = null),
                            child: const Text('Use BMI instead'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(_saving ? 'Saving...' : 'Save profile'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _numberField(
    TextEditingController controller,
    String label,
    IconData icon,
    num min,
    num max,
    String unit, {
    bool whole = false,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextFormField(
          controller: controller,
          keyboardType: TextInputType.numberWithOptions(decimal: !whole),
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() {}),
          validator: (value) =>
              whole && int.tryParse(value?.trim() ?? '') == null
                  ? 'Enter a whole number'
                  : _check(value, min, max, unit),
          decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
        ),
      );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: AppTheme.bodyLarge,
        ),
      );
}
