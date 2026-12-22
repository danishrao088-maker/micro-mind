import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../theme/app_theme.dart';
import '../../models/ai_recipe.dart';
import '../../viewmodels/kitchen_view_model.dart';
import '../../viewmodels/recipe_finder_view_model.dart';

/// Full recipe, with a shopping list for whatever the user does not have.
class AiRecipeScreen extends StatelessWidget {
  const AiRecipeScreen({required this.recipe, super.key});

  final AiRecipe recipe;

  Future<void> _addToGroceries(BuildContext context) async {
    final kitchen = context.read<KitchenViewModel>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      for (final item in recipe.missing) {
        await kitchen.addItem('grocery', item.label);
      }
      messenger.showSnackBar(
        const SnackBar(content: Text('Added to your grocery list.')),
      );
    } on Object catch (error) {
      debugPrint('Grocery list not saved: $error');
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not save the grocery list. Please try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final finder = context.watch<RecipeFinderViewModel>();
    final rating = finder.ratingOf(recipe.title);
    final missing = recipe.missing;

    return Scaffold(
      appBar: AppBar(title: Text(recipe.title)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            '${recipe.cuisine}  •  ${recipe.minutes} min  •  '
            'serves ${recipe.servings}',
          ),
          if (missing.isNotEmpty) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Shopping list', style: AppTheme.bodyLarge),
                    const SizedBox(height: 8),
                    for (final item in missing) Text('•  ${item.label}'),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: () => _addToGroceries(context),
                      icon: const Icon(Icons.add_shopping_cart),
                      label: const Text('Add to grocery list'),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          Text('Ingredients', style: AppTheme.headingSmall),
          const SizedBox(height: 8),
          for (final item in recipe.ingredients)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(
                    item.available
                        ? Icons.check_circle
                        : Icons.shopping_cart_outlined,
                    size: 18,
                    color: item.available ? AppColors.green : AppColors.yellow,
                    semanticLabel: item.available ? 'Available' : 'To buy',
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      item.label,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 20),
          Text('Method', style: AppTheme.headingSmall),
          const SizedBox(height: 8),
          for (final (index, step) in recipe.steps.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                '${index + 1}.  $step',
                style: const TextStyle(color: Colors.white, height: 1.5),
              ),
            ),
          if (recipe.healthNote.isNotEmpty)
            Text(
              'Health note: ${recipe.healthNote}',
              style: const TextStyle(color: AppColors.green, height: 1.4),
            ),
          const Divider(height: 36),
          Row(
            children: [
              const Expanded(
                child: Text('Was this a good suggestion?'),
              ),
              IconButton(
                tooltip: 'Good suggestion',
                onPressed: () => finder.rate(recipe.title, true),
                icon: Icon(
                  rating == true ? Icons.thumb_up : Icons.thumb_up_outlined,
                  color: AppColors.green,
                ),
              ),
              IconButton(
                tooltip: 'Bad suggestion',
                onPressed: () => finder.rate(recipe.title, false),
                icon: Icon(
                  rating == false
                      ? Icons.thumb_down
                      : Icons.thumb_down_outlined,
                  color: AppColors.pink,
                ),
              ),
            ],
          ),
          Text(
            'AI-written recipe. Check for ingredients you are allergic to.',
            style: AppTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
