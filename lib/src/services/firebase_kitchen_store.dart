import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

abstract interface class KitchenRemoteStore {
  String? get currentUserId;

  Stream<String?> get userIds;

  Stream<Map<String, Object?>?> watchKitchen(String userId);

  Future<void> saveKitchen(String userId, Map<String, Object?> value);
}

class FirebaseKitchenStore implements KitchenRemoteStore {
  static const _databaseUrl =
      'https://foodrecipe-c1c33-98731-default-rtdb.firebaseio.com';

  FirebaseKitchenStore({
    FirebaseAuth? auth,
    FirebaseDatabase? database,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _database = database ??
            FirebaseDatabase.instanceFor(
              app: Firebase.app(),
              databaseURL: _databaseUrl,
            );

  final FirebaseAuth _auth;
  final FirebaseDatabase _database;

  @override
  String? get currentUserId => _auth.currentUser?.uid;

  @override
  Stream<String?> get userIds =>
      _auth.authStateChanges().map((user) => user?.uid);

  @override
  Stream<Map<String, Object?>?> watchKitchen(String userId) {
    return _database.ref('users/$userId/kitchen').onValue.map((event) {
      final value = event.snapshot.value;
      if (value is! Map) return null;
      return value.map(
        (key, value) => MapEntry(key.toString(), value),
      );
    });
  }

  @override
  Future<void> saveKitchen(String userId, Map<String, Object?> value) {
    return _database.ref('users/$userId/kitchen').set(value);
  }
}
