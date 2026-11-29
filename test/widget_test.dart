import 'dart:async';

import 'package:finalproject/main.dart';
import 'package:finalproject/product.dart';
import 'package:finalproject/products.dart';
import 'package:finalproject/user_roles.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestProducts extends Fake implements Products {
  Product? saved;

  @override
  Stream<List<ProductEntry>> watch() async* {
    yield _entries;
    yield* _changes.stream;
  }

  final _changes = StreamController<List<ProductEntry>>.broadcast();

  List<ProductEntry> get _entries => [
    if (saved case final product?) (id: 'test-product', product: product),
  ];

  @override
  Future<void> update(ProductEntry entry, Product product) async {
    saved = product;
    _changes.add(_entries);
  }

  @override
  Future<void> adjustQuantity(String id, int change) async {
    final product = saved!;
    final quantity = product.quantity + change;
    if (quantity < 0) throw StockAdjustmentRejected.insufficientStock;

    saved = Product(
      name: product.name,
      quantity: quantity,
      pricePence: product.pricePence,
    );
    _changes.add(_entries);
  }

  @override
  Future<void> delete(ProductEntry entry) async {
    saved = null;
    _changes.add(_entries);
  }

  @override
  Future<String> add(Product product) async {
    saved = product;
    _changes.add(_entries);
    return 'test-product';
  }
}

class _TestUser extends Fake implements User {
  @override
  String get uid => 'test-user';

  @override
  String get email => 'staff@example.com';
}

class _TestCredential extends Fake implements UserCredential {
  @override
  User get user => _TestUser();
}

class _TestRoles extends Fake implements UserRoles {
  final role = StreamController<UserRole?>.broadcast();
  UserRole? savedRole;
  UserRole otherRole = UserRole.staff;

  @override
  Stream<UserRole?> watchRole(User user) async* {
    yield savedRole;
    yield* role.stream;
  }

  @override
  Future<UserRole?> prepareProfile(
    User user,
    UserRole selectedRole, {
    String? managerCode,
  }) async {
    if (savedRole != null) return savedRole;
    if (selectedRole == UserRole.staff) return savedRole = UserRole.staff;
    if (managerCode == null) return null;
    if (managerCode != '1234567890abcdef1234567890abcdef') {
      throw FirebaseException(
        code: 'permission-denied',
        plugin: 'firebase_database',
      );
    }
    return savedRole = UserRole.manager;
  }

  @override
  Stream<List<UserProfile>?> watchUsers() => Stream.value([
    (uid: 'other-user', email: 'other@example.com', role: otherRole),
  ]);

  @override
  Future<void> changeRole(UserProfile user, UserRole role) async {
    otherRole = role;
  }
}

class _TestAuth extends Fake implements FirebaseAuth {
  final session = StreamController<User?>();
  String? registeredPassword;
  @override
  User? currentUser;

  @override
  Stream<User?> authStateChanges() => session.stream;

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    if (registeredPassword != null) {
      throw FirebaseAuthException(code: 'email-already-in-use');
    }
    registeredPassword = password;
    session.add(currentUser = _TestUser());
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
    session.add(currentUser = _TestUser());
    return _TestCredential();
  }

  @override
  Future<void> signOut() async => session.add(currentUser = null);
}

void main() {
  testWidgets('Registration, logout, and login gate inventory', (tester) async {
    final auth = _TestAuth();
    addTearDown(auth.session.close);
    final roles = _TestRoles();
    addTearDown(roles.role.close);
    final products = _TestProducts();
    addTearDown(products._changes.close);
    await tester.pumpWidget(
      MyApp(auth: auth, roles: roles, products: products),
    );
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
    await tester.tap(find.text('Create account as Staff'));
    await tester.pumpAndSettle();
    expect(find.text('Inventory'), findsOneWidget);
    expect(find.text('Staff'), findsOneWidget);
    expect(find.text('Manage user permissions'), findsNothing);
    expect(find.text('Add product'), findsNothing);

    expect(find.text('No products yet.'), findsOneWidget);
    const item = Product(name: 'Packing boxes', quantity: 5, pricePence: 250);
    await products.add(item);
    await tester.pumpAndSettle();
    expect(find.text('Packing boxes'), findsOneWidget);
    expect(find.text('Quantity: 5 · £2.50'), findsOneWidget);
    expect(find.byTooltip('Edit Packing boxes'), findsNothing);
    expect(find.byTooltip('Delete Packing boxes'), findsNothing);
    final entry = (id: 'test-product', product: item);
    await tester.tap(find.byTooltip('Adjust stock for Packing boxes'));
    await tester.pumpAndSettle();
    final adjustment = find.widgetWithText(TextFormField, 'Change in quantity');
    await tester.enterText(adjustment, '0');
    await tester.tap(find.text('Save adjustment'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a non-zero whole number.'), findsOneWidget);
    await tester.enterText(adjustment, '-6');
    await tester.tap(find.text('Save adjustment'));
    await tester.pumpAndSettle();
    expect(
      find.text('There is not enough stock for this adjustment.'),
      findsOneWidget,
    );
    expect(products.saved?.quantity, 5);
    await tester.enterText(adjustment, '-5');
    await tester.tap(find.text('Save adjustment'));
    await tester.pumpAndSettle();
    expect(find.text('Quantity: 0 · £2.50'), findsOneWidget);
    expect(find.text('Inventory summary'), findsNothing);
    expect(find.text('Low-stock alert'), findsNothing);
    await products.delete(entry);
    await tester.pumpAndSettle();
    expect(find.text('No products yet.'), findsOneWidget);

    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Inventory'), findsNothing);

    await fillForm('wrong-password');
    await tester.tap(find.text('Log in as Staff'));
    await tester.pumpAndSettle();
    expect(find.text('The email or password is incorrect.'), findsOneWidget);
    expect(find.text('Inventory'), findsNothing);

    await tester.tap(find.text('Manager'));
    await tester.pumpAndSettle();
    await fillForm('test-password');
    await tester.tap(find.text('Log in as Manager'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('This account has staff access'),
      findsOneWidget,
    );
    expect(find.text('Inventory'), findsNothing);

    roles.savedRole = UserRole.manager;
    await tester.tap(find.text('Log in as Manager'));
    await tester.pumpAndSettle();
    expect(find.text('Inventory'), findsOneWidget);
    expect(find.text('Manage user permissions'), findsOneWidget);

    await tester.tap(find.text('Add product'));
    await tester.pumpAndSettle();
    final productFields = find.byType(TextFormField);
    await tester.enterText(productFields.at(0), '  Packing tape  ');
    await tester.enterText(productFields.at(1), '-1');
    await tester.enterText(productFields.at(2), '4.257');
    await tester.tap(find.text('Save product'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a non-negative whole number.'), findsOneWidget);
    expect(products.saved, isNull);

    await tester.enterText(productFields.at(1), '12');
    await tester.enterText(productFields.at(2), '4.25');
    await tester.tap(find.text('Save product'));
    await tester.pumpAndSettle();
    expect(products.saved?.name, 'Packing tape');
    expect(products.saved?.quantity, 12);
    expect(products.saved?.pricePence, 425);
    expect(find.text('Product added.'), findsOneWidget);
    expect(
      find.text('Total products: 1 · Low-stock products: 0'),
      findsOneWidget,
    );

    expect(find.text('Low-stock alert'), findsNothing);
    await products.adjustQuantity('test-product', -7);
    await tester.pumpAndSettle();
    expect(find.text('Low-stock alert'), findsNothing);
    await products.adjustQuantity('test-product', -1);
    await tester.pumpAndSettle();
    expect(find.text('Low-stock alert'), findsOneWidget);
    expect(
      find.text('Total products: 1 · Low-stock products: 1'),
      findsOneWidget,
    );
    products._changes.add([
      ...products._entries,
      (
        id: 'another-product',
        product: const Product(name: 'Boxes', quantity: 0, pricePence: 200),
      ),
      (
        id: 'in-stock-product',
        product: const Product(name: 'Labels', quantity: 5, pricePence: 100),
      ),
    ]);
    await tester.pumpAndSettle();
    expect(
      find.text('Total products: 3 · Low-stock products: 2'),
      findsOneWidget,
    );
    expect(find.textContaining('Low stock'), findsNWidgets(2));
    await products.adjustQuantity('test-product', 1);
    await tester.pumpAndSettle();
    expect(find.text('Low-stock alert'), findsNothing);

    await tester.tap(find.byTooltip('Edit Packing tape'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, '4.25'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Packing labels');
    await tester.tap(find.text('Save product'));
    await tester.pumpAndSettle();
    expect(products.saved?.name, 'Packing labels');

    await tester.tap(find.byTooltip('Delete Packing labels'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(products.saved, isNotNull);
    await tester.tap(find.byTooltip('Delete Packing labels'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(products.saved, isNull);
    expect(find.text('No products yet.'), findsOneWidget);
    expect(
      find.text('Total products: 0 · Low-stock products: 0'),
      findsOneWidget,
    );

    await tester.tap(find.text('Manage user permissions'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Change role for other@example.com'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Make manager'));
    await tester.pumpAndSettle();
    expect(roles.otherRole, UserRole.manager);

    roles.role.add(UserRole.staff);
    await tester.pumpAndSettle();
    expect(find.text('Manage user permissions'), findsNothing);
    expect(find.text('other@example.com'), findsNothing);
  });

  testWidgets('Manager registration requires a valid signup code', (
    tester,
  ) async {
    final auth = _TestAuth();
    final roles = _TestRoles();
    addTearDown(auth.session.close);
    addTearDown(roles.role.close);
    await tester.pumpWidget(
      MyApp(auth: auth, roles: roles, products: _TestProducts()),
    );
    auth.session.add(null);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Manager'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New here? Create an account'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'manager@example.com');
    await tester.enterText(fields.at(1), 'test-password');
    await tester.enterText(fields.at(2), 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa');
    await tester.tap(find.text('Create account as Manager'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('invalid, expired, or already used'),
      findsOneWidget,
    );
    expect(find.text('Inventory'), findsNothing);

    await tester.enterText(fields.at(2), '1234567890abcdef1234567890abcdef');
    await tester.tap(find.text('Create account as Manager'));
    await tester.pumpAndSettle();
    expect(find.text('Manage user permissions'), findsOneWidget);
  });
}
