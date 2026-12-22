import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_content.dart';
import '../models/food_item.dart';
import 'food_database.dart';

/// Everything the app reads from or writes to Cloud Firestore.
abstract interface class CloudStore {
  String? get currentUserId;
  Stream<String?> get userIds;

  /// The user's private document: `profile` and `plan`. Null when none exists.
  Future<Map<String, Object?>?> loadHealth(String userId);
  Future<void> saveHealth(String userId, Map<String, Object?> data);
  Future<void> deleteHealth(String userId);

  Future<AppContent?> loadContent();
  Future<List<FoodChange>> foodChangesSince(int millis);

  Future<void> registerUser(String userId);
  Future<void> countRecipe(String title);
  Future<void> countScan(String foodId, String name);
}

class FirestoreCloudStore implements CloudStore {
  FirestoreCloudStore({FirebaseAuth? auth, FirebaseFirestore? firestore})
      : _auth = auth ?? FirebaseAuth.instance,
        _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _health(String userId) =>
      _db.collection('health').doc(userId);

  @override
  String? get currentUserId => _auth.currentUser?.uid;

  @override
  Stream<String?> get userIds =>
      _auth.authStateChanges().map((user) => user?.uid);

  @override
  Future<Map<String, Object?>?> loadHealth(String userId) async =>
      (await _health(userId).get()).data();

  @override
  Future<void> saveHealth(String userId, Map<String, Object?> data) =>
      _health(userId).set(
        {...data, 'updatedAt': FieldValue.serverTimestamp()},
        SetOptions(mergeFields: [...data.keys, 'updatedAt']),
      );

  @override
  Future<void> deleteHealth(String userId) => _health(userId).delete();

  @override
  Future<AppContent?> loadContent() async {
    final data = (await _db.collection('content').doc('app').get()).data();
    return data == null ? null : AppContent.fromJson(data);
  }

  @override
  Future<List<FoodChange>> foodChangesSince(int millis) async {
    final result = await _db
        .collection('foods')
        .where(
          'updatedAt',
          // Inclusive: another entry may share the last timestamp we saw.
          isGreaterThanOrEqualTo: Timestamp.fromMillisecondsSinceEpoch(millis),
        )
        .get();
    return [
      for (final doc in result.docs)
        if (doc.data() case final data
            when data['updatedAt'] is Timestamp &&
                (data['deleted'] == true ||
                    FoodItem.tryParse(doc.id, data) != null))
          (
            id: doc.id,
            item: data['deleted'] == true
                ? null
                : FoodItem.tryParse(doc.id, data),
            updatedAt: (data['updatedAt'] as Timestamp).millisecondsSinceEpoch,
          ),
    ];
  }

  @override
  Future<void> registerUser(String userId) async {
    final ref = _db.collection('userIndex').doc(userId);
    if ((await ref.get()).exists) return;
    await ref.set({'createdAt': FieldValue.serverTimestamp()});
  }

  @override
  Future<void> countRecipe(String title) {
    final name = title.length > 80 ? title.substring(0, 80) : title;
    final id = name
        .toLowerCase()
        .replaceAll(RegExp('[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (id.isEmpty) return Future.value();
    return _count('recipeStats', id, name);
  }

  @override
  Future<void> countScan(String foodId, String name) =>
      _count('scanStats', foodId, name);

  Future<void> _count(String collection, String id, String name) =>
      _db.collection(collection).doc(id).set(
        {'name': name, 'count': FieldValue.increment(1)},
        SetOptions(merge: true),
      );
}
