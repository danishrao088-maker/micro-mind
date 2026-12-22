import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_content.dart';
import '../models/food_item.dart';
import '../services/cloud_store.dart';
import '../services/food_database.dart';

/// Disclaimers, privacy policy and the nutrition database: everything the admin
/// panel can update without a new app version.
class ContentViewModel extends ChangeNotifier {
  ContentViewModel({required CloudStore store, required FoodDatabase foods})
      : _store = store,
        _foods = foods;

  static const _cacheKey = 'app_content';

  final CloudStore _store;
  final FoodDatabase _foods;
  StreamSubscription<String?>? _userSubscription;
  AppContent _content = const AppContent();

  AppContent get content => _content;

  /// The medical disclaimer is shown once each time the app is launched.
  bool launchDisclaimerShown = false;

  /// Loads the saved text, then refreshes from Firestore after sign-in.
  Future<void> start() async {
    final preferences = await SharedPreferences.getInstance();
    final saved = preferences.getString(_cacheKey);
    if (saved != null) {
      try {
        _content = AppContent.fromJson(
          jsonDecode(saved) as Map<String, Object?>,
        );
      } on Object {
        await preferences.remove(_cacheKey);
      }
    }
    _userSubscription ??= _store.userIds.listen((userId) {
      if (userId != null) unawaited(refresh(userId));
    });
  }

  Future<void> refresh(String userId) async {
    Future<void> attempt(String what, Future<void> Function() action) async {
      try {
        await action();
      } on Object catch (error) {
        debugPrint('$what not refreshed: $error');
      }
    }

    await Future.wait([
      attempt('Content', () async {
        final latest = await _store.loadContent();
        if (latest == null) return;
        _content = latest;
        notifyListeners();
        final preferences = await SharedPreferences.getInstance();
        await preferences.setString(_cacheKey, jsonEncode(latest.toJson()));
      }),
      attempt('Food database', () async {
        await _foods.apply(
          await _store.foodChangesSince(await _foods.lastSync()),
        );
      }),
      attempt('User count', () => _store.registerUser(userId)),
    ]);
  }

  Future<List<FoodItem>> searchFoods(String query) => _foods.search(query);

  Future<FoodItem?> food(String id) => _foods.byId(id);

  void scanned(FoodItem item) {
    unawaited(
      _store.countScan(item.id, item.name).catchError(
            (Object error) => debugPrint('Scan count not saved: $error'),
          ),
    );
  }

  @override
  void dispose() {
    unawaited(_userSubscription?.cancel());
    super.dispose();
  }
}
