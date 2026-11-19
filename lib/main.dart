import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import 'auth_screen.dart';
import 'firebase_options.dart';
import 'permissions_screen.dart';
import 'user_roles.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(
    MyApp(
      auth: FirebaseAuth.instance,
      roles: UserRoles(FirebaseDatabase.instance),
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key, required this.auth, required this.roles});

  final FirebaseAuth auth;
  final UserRoles roles;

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
    required this.onSignOut,
  });

  final User user;
  final UserRoles roles;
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
                  child: PermissionsScreen(
                    roles: widget.roles,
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
