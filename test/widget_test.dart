import 'dart:async';

import 'package:finalproject/main.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestUser extends Fake implements User {
  @override
  String get uid => 'test-user';

  @override
  String get email => 'staff@example.com';
}

class _TestCredential extends Fake implements UserCredential {}

class _TestAuth extends Fake implements FirebaseAuth {
  final session = StreamController<User?>();
  String? registeredPassword;

  @override
  Stream<User?> authStateChanges() => session.stream;

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    registeredPassword = password;
    session.add(_TestUser());
    return _TestCredential();
  }

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    if (password != registeredPassword) {
      throw FirebaseAuthException(code: 'invalid-credential');
    }
    session.add(_TestUser());
    return _TestCredential();
  }

  @override
  Future<void> signOut() async => session.add(null);
}

void main() {
  testWidgets('Registration, logout, and login gate inventory', (tester) async {
    final auth = _TestAuth();
    addTearDown(auth.session.close);
    await tester.pumpWidget(MyApp(auth: auth));
    auth.session.add(null);
    await tester.pumpAndSettle();
    expect(find.text('Inventory'), findsNothing);

    Future<void> fillForm(String password) async {
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'staff@example.com');
      await tester.enterText(fields.at(1), password);
    }

    await tester.tap(find.text('New here? Create an account'));
    await tester.pumpAndSettle();
    await fillForm('test-password');
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Inventory'), findsOneWidget);

    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Inventory'), findsNothing);

    await fillForm('wrong-password');
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(find.text('The email or password is incorrect.'), findsOneWidget);
    expect(find.text('Inventory'), findsNothing);

    await fillForm('test-password');
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(find.text('Inventory'), findsOneWidget);
  });
}
