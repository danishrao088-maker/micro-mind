import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../theme/app_theme.dart';
import '../../models/ai_recipe.dart';
import '../../viewmodels/content_view_model.dart';
import '../../viewmodels/health_view_model.dart';
import '../../viewmodels/kitchen_view_model.dart';
import '../../viewmodels/recipe_finder_view_model.dart';
import '../disclaimers/disclaimer_dialog.dart';
import 'ai_recipe_screen.dart';

/// "What can I cook with what I have?"
class RecipeFinderScreen extends StatefulWidget {
  const RecipeFinderScreen({super.key});

  @override
  State<RecipeFinderScreen> createState() => _RecipeFinderScreenState();
}

class _RecipeFinderScreenState extends State<RecipeFinderScreen> {
  static const _common = [
    'Onion',
    'Tomato',
    'Potato',
    'Garlic',
    'Ginger',
    'Green chili',
    'Chicken',
    'Minced beef',
    'Eggs',
    'Rice',
    'Flour (atta)',
    'Lentils (daal)',
    'Chickpeas',
    'Yogurt',
    'Spinach',
    'Okra (bhindi)',
    'Cauliflower',
    'Peas',
    'Oil',
    'Garam masala',
  ];

  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _add() {
    context.read<RecipeFinderViewModel>().addIngredients(_input.text);
    _input.clear();
  }

  void _search() {
    if (_input.text.trim().isNotEmpty) _add();
    FocusScope.of(context).unfocus();
    context.read<RecipeFinderViewModel>().search(
          profile: context.read<HealthViewModel>().profile,
          dietaryPreferences: context.read<KitchenViewModel>().items('dietary'),
        );
  }

  @override
  Widget build(BuildContext context) {
    final finder = context.watch<RecipeFinderViewModel>();
    final pantry = context.watch<KitchenViewModel>().items('pantry');
    final chosen = finder.ingredients.map((item) => item.toLowerCase()).toSet();
    final suggestions =
        _common.where((item) => !chosen.contains(item.toLowerCase())).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Recipes from ingredients')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextField(
            controller: _input,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _add(),
            decoration: InputDecoration(
              hintText: 'Type ingredients, e.g. chicken, onion',
              prefixIcon: const Icon(Icons.kitchen_outlined),
              suffixIcon: IconButton(
                tooltip: 'Add ingredient',
                onPressed: _add,
                icon: const Icon(Icons.add_circle, color: AppColors.orange),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (finder.ingredients.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              children: [
                for (final item in finder.ingredients)
                  InputChip(
                    label: Text(item),
                    onDeleted: () => finder.removeIngredient(item),
                  ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          if (finder.ingredients.length < RecipeFinderViewModel.minIngredients)
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Text('Add at least 2-3 ingredients to get recipes.'),
            ),
          FilledButton.icon(
            onPressed: finder.canSearch ? _search : null,
            icon: const Icon(Icons.auto_awesome),
            label: const Text('Find recipes'),
          ),
          const SizedBox(height: 8),
          Text(
            'Your ingredients, conditions and food preferences are sent to the '
            'Groq AI service, without your name or email.',
            style: AppTheme.bodySmall,
          ),
          if (pantry.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => finder.addIngredients(pantry.join(',')),
                icon: const Icon(Icons.inventory_2_outlined),
                label: Text('Add my pantry (${pantry.length})'),
              ),
            ),
          const SizedBox(height: 20),
          if (finder.isLoading)
            const Column(
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 12),
                Text('Finding the closest recipes...'),
              ],
            )
          else if (finder.error != null)
            Text(finder.error!, style: const TextStyle(color: AppColors.pink))
          else ...[
            if (finder.hasSearched && finder.recipes.isEmpty)
              const Text(
                'No recipe matches these ingredients. Try adding one or two '
                'more.',
              ),
            if (finder.recipes.isNotEmpty &&
                finder.ingredients.length < 4 &&
                finder.recipes.every((recipe) => recipe.missing.length > 2))
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'Tip: add more ingredients for recipes you can cook without '
                  'shopping.',
                  style: TextStyle(color: AppColors.yellow),
                ),
              ),
            for (final recipe in finder.recipes) _RecipeTile(recipe: recipe),
            if (finder.recipes.isNotEmpty) ...[
              const SizedBox(height: 10),
              DisclaimerBanner(
                text: context.watch<ContentViewModel>().content.medical,
              ),
            ],
          ],
          const SizedBox(height: 10),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            initiallyExpanded: finder.recipes.isEmpty,
            shape: const Border(),
            title: const Text('Quick add'),
            children: [
              Wrap(
                spacing: 8,
                children: [
                  for (final item in suggestions)
                    ActionChip(
                      label: Text(item),
                      onPressed: () => finder.addIngredients(item),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RecipeTile extends StatelessWidget {
  const _RecipeTile({required this.recipe});

  final AiRecipe recipe;

  @override
  Widget build(BuildContext context) {
    final missing = recipe.missing.length;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        title: Text(
          recipe.title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          '${recipe.cuisine}  •  ${recipe.minutes} min\n'
          '${missing == 0 ? 'You have everything' : '$missing to buy'}',
          style: TextStyle(
            color: missing == 0 ? AppColors.green : Colors.white70,
            height: 1.5,
          ),
        ),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          context.read<RecipeFinderViewModel>().opened(recipe);
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => AiRecipeScreen(recipe: recipe),
            ),
          );
        },
      ),
    );
  }
}
