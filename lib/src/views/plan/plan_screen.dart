import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../theme/app_theme.dart';
import '../../models/health_profile.dart';
import '../../models/wellness_plan.dart';
import '../../viewmodels/content_view_model.dart';
import '../../viewmodels/health_view_model.dart';
import '../../viewmodels/kitchen_view_model.dart';
import '../disclaimers/disclaimer_dialog.dart';
import '../health/profile_form_screen.dart';

String slotLabel(String slot) => slot[0].toUpperCase() + slot.substring(1);

/// The personal 7-day diet and exercise plan.
class PlanScreen extends StatelessWidget {
  const PlanScreen({super.key});

  void _openProfile(BuildContext context) => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const ProfileFormScreen()),
      );

  Future<void> _generate(BuildContext context) async {
    final health = context.read<HealthViewModel>();
    final preferences = context.read<KitchenViewModel>().items('dietary');
    final accepted = await showDisclaimer(
      context,
      title: 'Before your plan',
      text: context.read<ContentViewModel>().content.medical,
      detail: 'Your age, BMI, goal, conditions and food preferences are sent '
          'to the Groq AI service to write the plan. Your name, email and '
          'photos are not.'
          '${health.plan == null ? '' : '\n\nThis replaces your current plan.'}',
      acceptLabel: 'I agree',
    );
    if (accepted) await health.generatePlan(dietaryPreferences: preferences);
  }

  @override
  Widget build(BuildContext context) {
    final health = context.watch<HealthViewModel>();
    final profile = health.profile, plan = health.plan;
    return Scaffold(
      appBar: AppBar(title: const Text('My 7-day plan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          DisclaimerBanner(
            text: context.watch<ContentViewModel>().content.medical,
          ),
          const SizedBox(height: 16),
          if (profile == null && health.isLoading)
            const Center(child: CircularProgressIndicator())
          else if (profile == null) ...[
            const Text(
              'Fill in your health profile first, so the plan fits your body '
              'and medical conditions.',
              style: TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () => _openProfile(context),
              child: const Text('Create health profile'),
            ),
          ] else ...[
            _ProfileSummary(
              profile: profile,
              onEdit: () => _openProfile(context),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: health.isGenerating ? null : () => _generate(context),
              icon: const Icon(Icons.auto_awesome),
              label: Text(
                health.isGenerating
                    ? 'Writing your plan...'
                    : plan == null
                        ? 'Generate My Plan'
                        : 'Generate a new plan',
              ),
            ),
          ],
          if (health.isGenerating)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: LinearProgressIndicator(),
            ),
          if (health.error != null) ...[
            const SizedBox(height: 12),
            Text(health.error!, style: const TextStyle(color: AppColors.pink)),
          ],
          if (plan != null) ...[
            const SizedBox(height: 22),
            Text(
              'Target: about ${plan.calorieTarget} kcal a day',
              style: AppTheme.bodyLarge,
            ),
            const Text('Tap a day for exercises, videos and to change meals.'),
            const SizedBox(height: 10),
            _PlanTable(plan: plan),
          ],
        ],
      ),
    );
  }
}

class _ProfileSummary extends StatelessWidget {
  const _ProfileSummary({required this.profile, required this.onEdit});

  final HealthProfile profile;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: const Icon(Icons.monitor_heart, color: AppColors.orange),
          title: Text(
            'BMI ${profile.bmi.toStringAsFixed(1)}  •  '
            '${profile.isAdult ? '${profile.bodyType.label}  •  ' : ''}'
            '${profile.goal.label}',
            style: const TextStyle(color: Colors.white),
          ),
          subtitle: Text(
            profile.conditions.isEmpty
                ? 'No medical conditions'
                : profile.conditions.map((item) => item.label).join(', '),
          ),
          trailing: const Icon(Icons.edit_outlined),
          onTap: onEdit,
        ),
      );
}

class _PlanTable extends StatelessWidget {
  const _PlanTable({required this.plan});

  final WellnessPlan plan;

  @override
  Widget build(BuildContext context) {
    Widget cell(String text, double width) => SizedBox(
          width: width,
          child: Text(
            text,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
        );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          showCheckboxColumn: false,
          columnSpacing: 18,
          dataRowMinHeight: 64,
          dataRowMaxHeight: 88,
          columns: [
            const DataColumn(label: Text('Day')),
            for (final slot in mealSlots)
              DataColumn(label: Text(slotLabel(slot))),
            const DataColumn(label: Text('Exercise')),
          ],
          rows: [
            for (final (index, day) in plan.days.indexed)
              DataRow(
                onSelectChanged: (_) => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => PlanDayScreen(day: index),
                  ),
                ),
                cells: [
                  DataCell(cell(day.name.substring(0, 3), 34)),
                  for (final slot in mealSlots)
                    DataCell(cell(day.meals[slot]?.dish ?? '-', 130)),
                  DataCell(
                    cell(
                      day.exercises
                          .map((item) => '${item.name}: ${item.amount}')
                          .join('\n'),
                      190,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// One day: meals that can be corrected, and exercises with video links.
class PlanDayScreen extends StatelessWidget {
  const PlanDayScreen({required this.day, super.key});

  final int day;

  Future<void> _editMeal(
    BuildContext context,
    String slot,
    String current,
  ) async {
    var text = current;
    final dish = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Change ${slotLabel(slot).toLowerCase()}'),
        content: TextFormField(
          initialValue: current,
          autofocus: true,
          maxLength: 120,
          onChanged: (value) => text = value,
          decoration: const InputDecoration(labelText: 'What will you eat?'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (dish == null || dish.trim() == current || !context.mounted) return;
    await context.read<HealthViewModel>().correctMeal(day, slot, dish);
  }

  Future<void> _openVideo(BuildContext context, Uri url) async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await launchUrl(url, mode: LaunchMode.externalApplication);
    } on Object catch (error) {
      debugPrint('Video not opened: $error');
    }
    if (!opened) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open the video.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = context.watch<HealthViewModel>().plan;
    if (plan == null) return const Scaffold();
    final item = plan.days[day];
    return Scaffold(
      appBar: AppBar(title: Text(item.name)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Meals', style: AppTheme.headingSmall),
          Text('About ${item.calories} kcal'),
          const SizedBox(height: 8),
          for (final slot in mealSlots)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(
                  item.meals[slot]?.dish ?? 'Not planned',
                  style: const TextStyle(color: Colors.white),
                ),
                subtitle: Text(
                  switch (item.meals[slot]?.calories ?? 0) {
                    0 => slotLabel(slot),
                    final calories => '${slotLabel(slot)}  •  ~$calories kcal',
                  },
                ),
                trailing: IconButton(
                  tooltip: 'Change ${slotLabel(slot).toLowerCase()}',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () =>
                      _editMeal(context, slot, item.meals[slot]?.dish ?? ''),
                ),
              ),
            ),
          const SizedBox(height: 16),
          Text('Exercise', style: AppTheme.headingSmall),
          const SizedBox(height: 8),
          for (final exercise in item.exercises)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(exercise.name, style: AppTheme.bodyLarge),
                    Text(
                      exercise.amount,
                      style: const TextStyle(color: AppColors.orange),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      exercise.instructions,
                      style: const TextStyle(height: 1.4),
                    ),
                    if (exercise.videoId.isNotEmpty)
                      TextButton.icon(
                        onPressed: () => _openVideo(context, exercise.videoUrl),
                        icon: const Icon(Icons.play_circle_outline),
                        label: const Text('Watch video'),
                      ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          const DisclaimerBanner(
            text: 'Stop if you feel pain, dizziness or short of breath, and '
                'talk to a doctor before starting new exercise.',
          ),
        ],
      ),
    );
  }
}
