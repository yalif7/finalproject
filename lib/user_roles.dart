import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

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
  UserRoles(FirebaseDatabase database)
    : _root = database.ref(),
      _users = database.ref('users');

  final DatabaseReference _root;
  final DatabaseReference _users;

  Future<UserRole?> prepareProfile(
    User user,
    UserRole selectedRole, {
    String? managerCode,
  }) async {
    final profile = _users.child(user.uid);
    final existing = await profile.child('role').get();
    if (existing.exists) return UserRole.fromValue(existing.value);

    final details = {'email': user.email, 'role': selectedRole.name};
    if (selectedRole == UserRole.staff) {
      final result = await profile.runTransaction((current) {
        return current == null
            ? Transaction.success(details)
            : Transaction.abort();
      }, applyLocally: false);
      if (result.committed) return UserRole.staff;

      final saved = await profile.child('role').get();
      return saved.exists ? UserRole.fromValue(saved.value) : null;
    }

    if (managerCode == null) return null;
    await _root.update({
      'users/${user.uid}': details,
      'managerSignupClaims/${user.uid}/code': managerCode,
      'managerSignupCodes/$managerCode/redeemedBy': user.uid,
    });
    return UserRole.manager;
  }

  Stream<UserRole?> watchRole(User user) {
    return _users.child('${user.uid}/role').onValue.map((event) {
      final value = event.snapshot.value;
      return value == null ? null : UserRole.fromValue(value);
    });
  }

  Stream<List<UserProfile>?> watchUsers() {
    return _users.orderByChild('email').onValue.map((event) {
      return event.snapshot.children.map((snapshot) {
        return (
          uid: snapshot.key!,
          email: snapshot.child('email').value as String,
          role: UserRole.fromValue(snapshot.child('role').value),
        );
      }).toList();
    });
  }

  Future<void> changeRole(UserProfile user, UserRole role) async {
    final result = await _users.child('${user.uid}/role').runTransaction((
      current,
    ) {
          // The SDK can start with null before it fetches the server value.
          // The rules reject writes to missing profiles.
          if (current != null && current != user.role.name) {
            return Transaction.abort();
          }
          return Transaction.success(role.name);
    }, applyLocally: false);
    if (!result.committed) {
      throw StateError('The role changed before the update could be saved.');
    }
  }
}
