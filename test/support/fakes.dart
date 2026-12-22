import 'dart:async';
import 'dart:convert';

import 'package:MicroMinds/src/models/app_content.dart';
import 'package:MicroMinds/src/models/wellness_plan.dart';
import 'package:MicroMinds/src/services/ai_nutrition_service.dart';
import 'package:MicroMinds/src/services/cloud_store.dart';
import 'package:MicroMinds/src/services/food_database.dart';
import 'package:MicroMinds/src/services/groq_chat_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class FakeCloudStore implements CloudStore {
  FakeCloudStore({this.currentUserId = 'user-1'});

  @override
  String? currentUserId;
  final users = StreamController<String?>.broadcast();
  final health = <String, Map<String, Object?>>{};
  final counted = <String>[];
  final registered = <String>[];
  AppContent? content;
  List<FoodChange> changes = [];
  bool offline = false;

  void _check() {
    if (offline) throw Exception('offline');
  }

  @override
  Stream<String?> get userIds => users.stream;

  @override
  Future<Map<String, Object?>?> loadHealth(String userId) async {
    _check();
    return health[userId];
  }

  @override
  Future<void> saveHealth(String userId, Map<String, Object?> data) async {
    _check();
    // Round-trip through JSON, as Firestore only stores plain values.
    health[userId] = {
      ...?health[userId],
      ...jsonDecode(jsonEncode(data)) as Map<String, Object?>,
    };
  }

  @override
  Future<void> deleteHealth(String userId) async {
    _check();
    health.remove(userId);
  }

  @override
  Future<AppContent?> loadContent() async {
    _check();
    return content;
  }

  @override
  Future<List<FoodChange>> foodChangesSince(int millis) async {
    _check();
    return [
      for (final change in changes)
        if (change.updatedAt >= millis) change,
    ];
  }

  @override
  Future<void> registerUser(String userId) async => registered.add(userId);

  @override
  Future<void> countRecipe(String title) async => counted.add(title);

  @override
  Future<void> countScan(String foodId, String name) async =>
      counted.add(foodId);
}

/// An AI service that answers with [reply] and records each request body.
AiNutritionService fakeAi(
  Object? reply, {
  List<Map<String, dynamic>>? requests,
  int status = 200,
}) =>
    AiNutritionService(
      GroqChatService(
        apiKey: 'test-key',
        client: MockClient((request) async {
          requests?.add(jsonDecode(request.body) as Map<String, dynamic>);
          return http.Response(
            jsonEncode({
              'choices': [
                {
                  'finish_reason': 'stop',
                  'message': {'content': jsonEncode(reply)},
                },
              ],
            }),
            status,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      ),
    );

Map<String, Object?> planReply() => {
      for (final day in weekDays)
        day.toLowerCase(): {
          for (final slot in mealSlots)
            slot: {'dish': '$day $slot daal', 'kcal': 450},
        },
    };

Map<String, Object?> recipeReply() => {
      'recipes': [
        {
          'title': 'Chicken Karahi',
          'cuisine': 'Pakistani',
          'minutes': 45,
          'servings': 4,
          'ingredients': [
            {
              'name': 'Chicken pieces',
              'quantity': '1 kg',
              'from_user': 'chicken'
            },
            {'name': 'Tomatoes', 'quantity': '4', 'from_user': 'tomato'},
            // The AI wrongly claims the user has ginger.
            {'name': 'Ginger', 'quantity': '1 tbsp', 'from_user': 'ginger'},
            {'name': 'Yogurt', 'quantity': '1/2 cup', 'from_user': ''},
          ],
          'steps': ['Heat the oil.', 'Cook the chicken.'],
          'health_note': 'Use less oil.',
        },
        {
          'title': 'Tomato Omelette',
          'cuisine': 'Pakistani',
          'minutes': 10,
          'servings': 1,
          'ingredients': [
            {'name': 'Tomato', 'quantity': '1', 'from_user': 'tomato'},
            {'name': 'Salt', 'quantity': 'to taste', 'from_user': ''},
          ],
          'steps': ['Cook.'],
          'health_note': '',
        },
      ],
    };
