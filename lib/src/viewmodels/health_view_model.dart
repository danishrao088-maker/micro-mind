import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/health_profile.dart';
import '../models/wellness_plan.dart';
import '../services/ai_nutrition_service.dart';
import '../services/cloud_store.dart';
import '../services/exercise_planner.dart';
import '../services/groq_chat_service.dart';

/// The signed-in user's health profile and 7-day plan. Firestore is the source
/// of truth; a copy on the phone keeps both readable offline.
class HealthViewModel extends ChangeNotifier {
  HealthViewModel({required CloudStore store, required AiNutritionService ai})
      : _store = store,
        _ai = ai;

  final CloudStore _store;
  final AiNutritionService _ai;
  StreamSubscription<String?>? _userSubscription;

  String? _userId;
  HealthProfile? _profile;
  WellnessPlan? _plan;
  bool _loading = false;
  bool _generating = false;
  String? _error;

  HealthProfile? get profile => _profile;
  WellnessPlan? get plan => _plan;
  bool get isLoading => _loading;

  /// True only when a signed-in user is known to have no profile yet.
  bool get needsProfile =>
      _userId != null && !_loading && _error == null && _profile == null;
  bool get isGenerating => _generating;
  String? get error => _error;

  void start() {
    _userSubscription ??= _store.userIds.listen((userId) {
      if (userId != _userId) unawaited(load(userId));
    });
    unawaited(load(_store.currentUserId));
  }

  Future<void> load(String? userId) async {
    _userId = userId;
    _profile = null;
    _plan = null;
    _error = null;
    _generating = false;
    _loading = userId != null;
    notifyListeners();
    if (userId == null) return;

    final preferences = await SharedPreferences.getInstance();
    if (userId != _userId) return;
    final cached = preferences.getString(_cacheKey(userId));
    if (cached != null) {
      try {
        _read(jsonDecode(cached) as Map<String, Object?>);
        notifyListeners();
      } on Object {
        await preferences.remove(_cacheKey(userId));
      }
    }
    try {
      final remote =
          await _store.loadHealth(userId).timeout(const Duration(seconds: 15));
      if (userId != _userId) return;
      _read(remote ?? const {});
      await _cache(userId);
    } on Object catch (error) {
      debugPrint('Health data could not be refreshed: $error');
      if (userId != _userId) return;
      if (_profile == null) {
        _error = 'Could not load your health profile. Check your connection.';
      }
    }
    if (userId != _userId) return;
    _loading = false;
    notifyListeners();
  }

  /// Fails when the profile could not be stored, so the form can say so.
  Future<void> saveProfile(HealthProfile profile) async {
    final userId = _requireUser();
    await _store.saveHealth(userId, {'profile': profile.toJson()}).timeout(
        const Duration(seconds: 15));
    if (userId != _userId) return;
    _profile = profile;
    _error = null;
    await _cache(userId);
    notifyListeners();
  }

  Future<void> generatePlan(
      {List<String> dietaryPreferences = const []}) async {
    final profile = _profile;
    if (profile == null || _generating) return;
    final userId = _requireUser();
    _generating = true;
    _error = null;
    notifyListeners();
    try {
      final meals = await _ai.createDietPlan(
        profile: profile,
        dietaryPreferences: dietaryPreferences,
      );
      if (userId != _userId) return;
      final exercises = ExercisePlanner.week(profile);
      await _setPlan(
        userId,
        WellnessPlan(
          createdAt: DateTime.now(),
          calorieTarget: profile.calorieTarget,
          days: [
            for (var day = 0; day < weekDays.length; day++)
              PlanDay(
                name: weekDays[day],
                meals: meals[day],
                exercises: exercises[day],
              ),
          ],
        ),
      );
    } on GroqApiException catch (error) {
      if (userId == _userId) _error = error.message;
    } finally {
      if (userId == _userId) {
        _generating = false;
        notifyListeners();
      }
    }
  }

  /// Replaces one meal with the user's own choice.
  Future<void> correctMeal(int day, String slot, String dish) async {
    final plan = _plan;
    final text = dish.trim();
    if (plan == null || text.isEmpty) return;
    await _setPlan(
      _requireUser(),
      plan.withMeal(day, slot, PlannedMeal(dish: text, calories: 0)),
    );
  }

  Future<void> deleteHealthData() async {
    final userId = _requireUser();
    await _store.deleteHealth(userId).timeout(const Duration(seconds: 15));
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_cacheKey(userId));
    if (userId != _userId) return;
    _profile = null;
    _plan = null;
    notifyListeners();
  }

  Future<void> _setPlan(String userId, WellnessPlan plan) async {
    _plan = plan;
    await _cache(userId);
    notifyListeners();
    try {
      await _store.saveHealth(
          userId, {'plan': plan.toJson()}).timeout(const Duration(seconds: 15));
    } on Object catch (error) {
      debugPrint('Plan could not be backed up: $error');
      if (userId == _userId) {
        _error = 'Your plan is saved on this phone but not backed up yet. '
            'Check your connection.';
        notifyListeners();
      }
    }
  }

  void _read(Map<String, Object?> data) {
    Map<String, Object?>? map(Object? value) => value is Map
        ? value.map((key, value) => MapEntry(key.toString(), value))
        : null;
    _profile = HealthProfile.tryParse(map(data['profile']));
    _plan = WellnessPlan.tryParse(map(data['plan']));
  }

  Future<void> _cache(String userId) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _cacheKey(userId),
      jsonEncode({'profile': _profile?.toJson(), 'plan': _plan?.toJson()}),
    );
  }

  String _requireUser() =>
      _userId ?? (throw StateError('Sign in to use this feature.'));

  static String _cacheKey(String userId) => 'health_$userId';

  @override
  void dispose() {
    unawaited(_userSubscription?.cancel());
    super.dispose();
  }
}
