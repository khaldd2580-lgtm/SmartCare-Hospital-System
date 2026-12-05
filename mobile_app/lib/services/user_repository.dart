import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_role.dart';

/// Source of the signed-in account's role. Kept as an interface so the role
/// gate can be tested without Firebase.
abstract class RoleSource {
  /// Emits the role of [uid]. Emits null when the account has no `users/{uid}`
  /// document or its role is not `admin` / `nurse`.
  Stream<UserRole?> streamRole(String uid);
}

/// Read-only access to `users/{uid}` (Firestore rules allow a user to read
/// their own document and forbid every client write).
class UserRepository implements RoleSource {
  UserRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Stream<UserRole?> streamRole(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .snapshots(includeMetadataChanges: true)
        // A "missing" document that only comes from an empty local cache is not
        // an answer yet; wait for the server before rejecting the account.
        .where((snapshot) => snapshot.exists || !snapshot.metadata.isFromCache)
        .map((snapshot) => roleFromUserData(snapshot.data()));
  }
}
