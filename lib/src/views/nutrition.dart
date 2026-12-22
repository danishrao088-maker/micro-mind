import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme/app_theme.dart';
import '../viewmodels/health_view_model.dart';
import '../viewmodels/kitchen_view_model.dart';
import 'kitchen/collection_screen.dart';
import 'plan/plan_screen.dart';

class NutritionPage extends StatelessWidget with ThemeColors {
  const NutritionPage({super.key});

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<HealthViewModel>().profile;
    final kitchen = context.watch<KitchenViewModel>();
    final hydrationProgress = (kitchen.waterLitres / 2.5).clamp(0.0, 1.0);
    final plannedMeals = kitchen.items('meal_plan');

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(title: const Text('Nutrition')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.calendar_month,
                color: AppColors.orange,
              ),
              title: const Text(
                'My 7-day diet & exercise plan',
                style: TextStyle(color: Colors.white),
              ),
              subtitle: Text(
                profile == null
                    ? 'Set up your health profile to start'
                    : 'Goal: ${profile.goal.label}  •  '
                        'BMI ${profile.bmi.toStringAsFixed(1)}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const PlanScreen()),
              ),
            ),
          ),
          const SizedBox(height: 22),
          _TrackerCard(
            icon: Icons.water_drop_outlined,
            title: 'Water today',
            subtitle:
                '${kitchen.waterLitres.toStringAsFixed(2)} L of 2.50 L goal',
            progress: hydrationProgress,
            actionLabel: 'Add 250 ml',
            onAction: () => kitchen.addWater(),
          ),
          const SizedBox(height: 12),
          _TrackerCard(
            icon: Icons.restaurant_menu,
            title: 'Meal plan',
            subtitle: '${plannedMeals.length} meals added',
            progress: plannedMeals.isEmpty ? 0 : 1,
            actionLabel: 'Manage',
            onAction: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const CollectionScreen(
                  title: 'Meal plan',
                  listKey: 'meal_plan',
                  addHint: 'e.g. Vegetable soup',
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'Track your meals',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            'Add meals to your plan to keep a personal record. Nutrition '
            'values are not estimated unless supplied by a recipe.',
            style: TextStyle(color: Colors.grey.shade400, height: 1.4),
          ),
          const SizedBox(height: 14),
          if (plannedMeals.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Your meal plan is empty.',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
            )
          else
            ...plannedMeals.map(
              (meal) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(Icons.restaurant, color: AppColors.green),
                  title: Text(meal,
                      style: const TextStyle(color: Colors.white)),
                ),
              ),
            ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const CollectionScreen(
                  title: 'Grocery list',
                  listKey: 'grocery',
                  addHint: 'e.g. Tomatoes',
                ),
              ),
            ),
            icon: const Icon(Icons.shopping_basket_outlined),
            label: const Text('Open grocery list'),
          ),
        ],
      ),
    );
  }
}

class _TrackerCard extends StatelessWidget {
  const _TrackerCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.progress,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final double progress;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Icon(icon, color: AppColors.blue),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(height: 3),
                      Text(subtitle),
                    ],
                  ),
                ),
                TextButton(onPressed: onAction, child: Text(actionLabel)),
              ],
            ),
            const SizedBox(height: 10),
            LinearProgressIndicator(value: progress),
          ],
        ),
      ),
    );
  }
}
