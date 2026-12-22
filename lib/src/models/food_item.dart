/// Nutrition facts for one fruit or vegetable, per 100 g.
class FoodItem {
  const FoodItem({
    required this.id,
    required this.name,
    required this.category,
    required this.calories,
    required this.carbs,
    required this.protein,
    required this.fat,
    required this.fiber,
    required this.tip,
  });

  final String id;
  final String name;
  final String category;
  final double calories;
  final double carbs;
  final double protein;
  final double fat;
  final double fiber;
  final String tip;

  /// Returns null when a required value is missing or not a usable number, so a
  /// bad admin entry can never replace a good local one.
  static FoodItem? tryParse(String id, Map<String, Object?> data) {
    double? number(String key) {
      final value = data[key];
      return value is num && value.isFinite && value >= 0
          ? value.toDouble()
          : null;
    }

    final name = data['name'];
    final calories = number('calories');
    final carbs = number('carbs');
    final protein = number('protein');
    final fat = number('fat');
    final fiber = number('fiber');
    if (id.isEmpty ||
        name is! String ||
        name.trim().isEmpty ||
        calories == null ||
        carbs == null ||
        protein == null ||
        fat == null ||
        fiber == null) {
      return null;
    }
    return FoodItem(
      id: id,
      name: name.trim(),
      category: data['category'] == 'fruit' ? 'fruit' : 'vegetable',
      calories: calories,
      carbs: carbs,
      protein: protein,
      fat: fat,
      fiber: fiber,
      tip: data['tip'] is String ? (data['tip'] as String).trim() : '',
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'category': category,
        'calories': calories,
        'carbs': carbs,
        'protein': protein,
        'fat': fat,
        'fiber': fiber,
        'tip': tip,
      };
}
