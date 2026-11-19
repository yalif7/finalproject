import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

enum UserRole {
  staff('Staff'),
  manager('Manager');

  const UserRole(this.label);
  final String label;

  static UserRole fromValue(Object? value) => switch (value) {
    'manager' => manager,
    'staff' => staff,
    _ => throw const FormatException('Unknown user role'),
  };
}

final managerSignupCodePattern = RegExp(r'^[a-f0-9]{32}$');

typedef UserProfile = ({String uid, String email, UserRole role});

class UserRoles {
  UserRoles(FirebaseFirestore firestore)
    : _firestore = firestore,
      _users = firestore.collection('users');

  final FirebaseFirestore _firestore;
  final CollectionReference<Map<String, dynamic>> _users;

  Future<UserRole?> prepareProfile(
    User user,
    UserRole selectedRole, {
    String? managerCode,
  }) async {
    final profile = _users.doc(user.uid);
    if (selectedRole == UserRole.staff) {
      return _firestore.runTransaction((transaction) async {
        final current = await transaction.get(profile);
        if (current.exists) return UserRole.fromValue(current.data()?['role']);
        transaction.set(profile, {
          'email': user.email,
          'role': UserRole.staff.name,
        });
        return UserRole.staff;
      });
    }

    final existing = await profile.get(const GetOptions(source: Source.server));
    if (existing.exists) return UserRole.fromValue(existing.data()?['role']);
    if (managerCode == null) return null;

    final batch = _firestore.batch();
    batch.set(profile, {'email': user.email, 'role': UserRole.manager.name});
    batch.set(_firestore.collection('managerSignupClaims').doc(user.uid), {
      'code': managerCode,
    });
    batch.update(_firestore.collection('managerSignupCodes').doc(managerCode), {
      'redeemedBy': user.uid,
    });
    await batch.commit();
    return UserRole.manager;
  }

  Stream<UserRole?> watchRole(User user) async* {
    final profile = _users.doc(user.uid);
    await for (final snapshot in profile.snapshots(
      includeMetadataChanges: true,
    )) {
      if (snapshot.metadata.isFromCache || snapshot.metadata.hasPendingWrites) {
        yield null;
      } else {
        yield UserRole.fromValue(snapshot.data()?['role']);
      }
    }
  }

  Stream<List<UserProfile>?> watchUsers() {
    return _users.orderBy('email').snapshots(includeMetadataChanges: true).map((
      snapshot,
    ) {
      if (snapshot.metadata.isFromCache || snapshot.metadata.hasPendingWrites) {
        return null;
      }
      return snapshot.docs.map((doc) {
        final data = doc.data();
        return (
          uid: doc.id,
          email: data['email'] as String,
          role: UserRole.fromValue(data['role']),
        );
      }).toList();
    });
  }

  Future<void> changeRole(UserProfile user, UserRole role) {
    final profile = _users.doc(user.uid);
    return _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(profile);
      if (snapshot.data()?['role'] != user.role.name) {
        throw StateError('The role changed before the update could be saved.');
      }
      transaction.update(profile, {'role': role.name});
    });
  }
}
