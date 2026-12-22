import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/ai_recipe.dart';
import '../models/health_profile.dart';
import '../services/ai_nutrition_service.dart';
import '../services/cloud_store.dart';
import '../services/groq_chat_service.dart';

class RecipeFinderViewModel extends ChangeNotifier {
  RecipeFinderViewModel({
    required AiNutritionService ai,
    required CloudStore store,
  })  : _ai = ai,
        _store = store {
    unawaited(_loadRatings());
  }

  static const minIngredients = 2;
  static const _ratingsKey = 'recipe_ratings';

  final AiNutritionService _ai;
  final CloudStore _store;
  final List<String> _ingredients = [];
  List<AiRecipe> _recipes = [];
  Map<String, bool> _ratings = {};
  bool _loading = false;
  bool _searched = false;
  String? _error;

  List<String> get ingredients => List.unmodifiable(_ingredients);
  List<AiRecipe> get recipes => List.unmodifiable(_recipes);
  bool get isLoading => _loading;
  bool get hasSearched => _searched;
  String? get error => _error;
  bool get canSearch => _ingredients.length >= minIngredients && !_loading;

  /// true = thumbs up, false = thumbs down, null = not rated.
  bool? ratingOf(String title) => _ratings[title];

  /// Accepts one ingredient or a comma-separated list.
  void addIngredients(String text) {
    for (final part in text.split(RegExp(r'[,\n]'))) {
      final value = part.trim();
      if (value.isEmpty || value.length > 40 || _ingredients.length >= 30) {
        continue;
      }
      if (_ingredients
          .any((item) => item.toLowerCase() == value.toLowerCase())) {
        continue;
      }
      _ingredients.add(value);
    }
    notifyListeners();
  }

  void removeIngredient(String value) {
    _ingredients.remove(value);
    notifyListeners();
  }

  Future<void> search({
    HealthProfile? profile,
    List<String> dietaryPreferences = const [],
  }) async {
    if (!canSearch) return;
    _loading = true;
    _error = null;
    _recipes = [];
    notifyListeners();
    try {
      List<String> rated(bool liked) => _ratings.entries
          .where((entry) => entry.value == liked)
          .map((entry) => entry.key)
          .toList()
          .reversed
          .toList();
      _recipes = await _ai.findRecipes(
        ingredients: List.of(_ingredients),
        profile: profile,
        dietaryPreferences: dietaryPreferences,
        liked: rated(true),
        disliked: rated(false),
      );
      _searched = true;
    } on GroqApiException catch (error) {
      _error = error.message;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void opened(AiRecipe recipe) {
    unawaited(
      _store.countRecipe(recipe.title).catchError(
            (Object error) => debugPrint('Recipe count not saved: $error'),
          ),
    );
  }

  /// Ratings stay on the phone and steer later suggestions. Tapping the same
  /// thumb again removes the rating.
  Future<void> rate(String title, bool liked) async {
    final previous = _ratings.remove(title);
    if (previous != liked) _ratings[title] = liked;
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_ratingsKey, jsonEncode(_ratings));
  }

  Future<void> _loadRatings() async {
    final preferences = await SharedPreferences.getInstance();
    final saved = preferences.getString(_ratingsKey);
    if (saved == null) return;
    try {
      _ratings = {
        ...Map<String, bool>.from(jsonDecode(saved) as Map),
        ..._ratings,
      };
      notifyListeners();
    } on Object {
      await preferences.remove(_ratingsKey);
    }
  }
}
