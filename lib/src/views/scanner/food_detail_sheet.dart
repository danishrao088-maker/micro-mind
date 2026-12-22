import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';
import '../../models/food_item.dart';

/// Nutrition facts per 100 g for one fruit or vegetable.
class FoodDetails extends StatelessWidget {
  const FoodDetails({required this.item, super.key});

  final FoodItem item;

  static String _format(double value) => value == value.roundToDouble()
      ? '${value.round()}'
      : value.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    Widget value(String label, String text, Color color) => Expanded(
          child: Column(
            children: [
              Text(
                text,
                style: TextStyle(
                  color: color,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(label, style: AppTheme.bodySmall),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(item.name, style: AppTheme.headingSmall),
        Text(
          '${_format(item.calories)} kcal per 100 g  •  approximate',
          style: const TextStyle(color: Colors.white70),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            value('Carbs', '${_format(item.carbs)} g', AppColors.blue),
            value('Protein', '${_format(item.protein)} g', AppColors.green),
            value('Fat', '${_format(item.fat)} g', AppColors.yellow),
            value('Fiber', '${_format(item.fiber)} g', AppColors.orange),
          ],
        ),
        if (item.tip.isNotEmpty) ...[
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.lightbulb_outline,
                  color: AppColors.yellow, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.tip,
                  style: const TextStyle(color: Colors.white, height: 1.4),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

Future<void> showFoodSheet(BuildContext context, FoodItem item) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.card,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: FoodDetails(item: item),
        ),
      ),
    );
