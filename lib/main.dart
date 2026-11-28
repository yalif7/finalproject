import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import 'add_product_form.dart';
import 'auth_screen.dart';
import 'firebase_options.dart';
import 'permissions_screen.dart';
import 'product.dart';
import 'products.dart';
import 'user_roles.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(
    MyApp(
      auth: FirebaseAuth.instance,
      roles: UserRoles(FirebaseDatabase.instance),
      products: Products(FirebaseDatabase.instance),
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({
    super.key,
    required this.auth,
    required this.roles,
    required this.products,
  });

  final FirebaseAuth auth;
  final UserRoles roles;
  final Products products;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final _session = widget.auth.authStateChanges();
  bool _allowSession = true;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Small Business Inventory Manager',
      theme: ThemeData(colorSchemeSeed: Colors.teal),
      home: StreamBuilder<User?>(
        stream: _session,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Scaffold(
              body: Center(child: Text('Could not check your sign-in status.')),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          final user = snapshot.data;
          if (user == null || !_allowSession) {
            return AuthScreen(
              auth: widget.auth,
              roles: widget.roles,
              onSessionAllowed: (allowed) {
                setState(() => _allowSession = allowed);
              },
            );
          }
          return InventoryScreen(
            key: ValueKey(user.uid),
            user: user,
            roles: widget.roles,
            products: widget.products,
            onSignOut: widget.auth.signOut,
          );
        },
      ),
    );
  }
}

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({
    super.key,
    required this.user,
    required this.roles,
    required this.products,
    required this.onSignOut,
  });

  final User user;
  final UserRoles roles;
  final Products products;
  final Future<void> Function() onSignOut;

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  late Stream<UserRole?> _role = widget.roles.watchRole(widget.user);
  bool _signingOut = false;

  void _retryRole() {
    setState(() => _role = widget.roles.watchRole(widget.user));
  }

  Future<void> _signOut() async {
    setState(() => _signingOut = true);
    try {
      await widget.onSignOut();
    } on FirebaseAuthException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not log out. Please try again.')),
      );
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventory'),
        actions: [
          TextButton(
            onPressed: _signingOut ? null : _signOut,
            child: const Text('Log out'),
          ),
        ],
      ),
      body: StreamBuilder<UserRole?>(
        stream: _role,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not load your account permissions.'),
                  TextButton(onPressed: _retryRole, child: const Text('Retry')),
                ],
              ),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final role = snapshot.data;
          if (role == null) {
            return const Center(
              child: Text(
                'Connect to the internet to verify your permissions.',
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                title: Text(widget.user.email ?? 'Signed in'),
                subtitle: Text(role.label),
              ),
              if (role == UserRole.manager)
                Expanded(
                  child: _ManagerInventory(
                    roles: widget.roles,
                    products: widget.products,
                    currentUid: widget.user.uid,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _ManagerInventory extends StatefulWidget {
  const _ManagerInventory({
    required this.roles,
    required this.products,
    required this.currentUid,
  });

  final UserRoles roles;
  final Products products;
  final String currentUid;

  @override
  State<_ManagerInventory> createState() => _ManagerInventoryState();
}

class _ManagerInventoryState extends State<_ManagerInventory> {
  late var _products = widget.products.watch();
  bool _showForm = false;
  bool _showPermissions = false;
  ProductEntry? _editing;
  String? _deletingId;

  void _openForm([ProductEntry? entry]) {
    setState(() {
      _editing = entry;
      _showForm = true;
    });
  }

  Future<void> _delete(ProductEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete product?'),
        content: Text('Delete ${entry.product.name} from inventory?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || _deletingId != null) return;
    setState(() => _deletingId = entry.id);
    String message;
    try {
      await widget.products.delete(entry);
      message = 'Product deleted.';
    } on ProductChanged {
      message =
          'This product changed. Review the latest details before deleting.';
    } on FirebaseException {
      message =
          'Could not delete the product. Check your access and try again.';
    } finally {
      if (mounted) setState(() => _deletingId = null);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (_showForm) {
      return AddProductForm(
        products: widget.products,
        entry: _editing,
        onClose: () => setState(() {
          _showForm = false;
          if (!_showPermissions) _products = widget.products.watch();
        }),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _deletingId == null ? () => _openForm() : null,
                icon: const Icon(Icons.add),
                label: const Text('Add product'),
              ),
              TextButton(
                onPressed: () => setState(() {
                  _showPermissions = !_showPermissions;
                  if (!_showPermissions) _products = widget.products.watch();
                }),
                child: Text(
                  _showPermissions
                      ? 'Back to products'
                      : 'Manage user permissions',
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _showPermissions
              ? PermissionsScreen(
                  roles: widget.roles,
                  currentUid: widget.currentUid,
                )
              : StreamBuilder<List<ProductEntry>>(
                  stream: _products,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const Center(
                        child: Text('Could not load products.'),
                      );
                    }
                    final entries = snapshot.data;
                    if (entries == null) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (entries.isEmpty) {
                      return const Center(child: Text('No products yet.'));
                    }
                    return ListView.builder(
                      itemCount: entries.length,
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        final product = entry.product;
                        return ListTile(
                          title: Text(product.name),
                          subtitle: Text(
                            'Quantity: ${product.quantity} · £${product.priceText}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Edit ${product.name}',
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: _deletingId == null
                                    ? () => _openForm(entry)
                                    : null,
                              ),
                              IconButton(
                                tooltip: 'Delete ${product.name}',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: _deletingId == null
                                    ? () => _delete(entry)
                                    : null,
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }
}
