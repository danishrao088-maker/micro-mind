class RecipeIngredient {
  const RecipeIngredient({
    required this.name,
    required this.quantity,
    required this.available,
  });

  final String name;
  final String quantity;
  final bool available;

  String get label => quantity.isEmpty ? name : '$quantity $name';
}

class AiRecipe {
  const AiRecipe({
    required this.title,
    required this.cuisine,
    required this.minutes,
    required this.servings,
    required this.ingredients,
    required this.steps,
    required this.healthNote,
  });

  final String title;
  final String cuisine;
  final int minutes;
  final int servings;
  final List<RecipeIngredient> ingredients;
  final List<String> steps;
  final String healthNote;

  List<RecipeIngredient> get missing =>
      ingredients.where((ingredient) => !ingredient.available).toList();

  /// [userIngredients] decides what is really available: the AI only names which
  /// of the user's items it used, and a name the user never entered is ignored.
  static AiRecipe? tryParse(Object? json, List<String> userIngredients) {
    if (json is! Map) return null;
    final title = json['title'];
    final rawIngredients = json['ingredients'], rawSteps = json['steps'];
    if (title is! String || title.trim().isEmpty) return null;
    if (rawIngredients is! List || rawSteps is! List) return null;

    final owned = userIngredients.map(_normalize).toSet();
    final ingredients = <RecipeIngredient>[];
    for (final item in rawIngredients) {
      if (item is! Map || item['name'] is! String) continue;
      final name = (item['name'] as String).trim();
      if (name.isEmpty) continue;
      final used = item['from_user'];
      ingredients.add(
        RecipeIngredient(
          name: name,
          quantity: item['quantity']?.toString().trim() ?? '',
          available: _alwaysAvailable.contains(_normalize(name)) ||
              owned.contains(_normalize(name)) ||
              (used is String && owned.contains(_normalize(used))),
        ),
      );
    }
    final steps = rawSteps
        .whereType<String>()
        .map((step) => step.trim())
        .where((step) => step.isNotEmpty)
        .toList();
    if (ingredients.isEmpty || steps.isEmpty) return null;
    return AiRecipe(
      title: title.trim(),
      cuisine: json['cuisine']?.toString() ?? '',
      minutes: (json['minutes'] as num?)?.round() ?? 0,
      servings: (json['servings'] as num?)?.round() ?? 0,
      ingredients: ingredients,
      steps: steps,
      healthNote: json['health_note']?.toString().trim() ?? '',
    );
  }

  static const _alwaysAvailable = {'water', 'salt'};

  static String _normalize(String value) {
    final text = value.toLowerCase().trim();
    if (text.endsWith('oes')) return text.substring(0, text.length - 2);
    if (text.endsWith('ies')) return '${text.substring(0, text.length - 3)}y';
    if (text.endsWith('s') && !text.endsWith('ss')) {
      return text.substring(0, text.length - 1);
    }
    return text;
  }
}
