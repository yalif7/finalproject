import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'auth_screen.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(MyApp(auth: FirebaseAuth.instance));
}

class MyApp extends StatefulWidget {
  const MyApp({super.key, required this.auth});

  final FirebaseAuth auth;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final _session = widget.auth.authStateChanges();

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
          if (user == null) {
            return AuthScreen(auth: widget.auth);
          }
          return InventoryScreen(
            key: ValueKey(user.uid),
            email: user.email,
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
    required this.email,
    required this.onSignOut,
  });

  final String? email;
  final Future<void> Function() onSignOut;

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  bool _signingOut = false;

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
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(widget.email ?? 'Signed in', textAlign: TextAlign.center),
        ),
      ),
    );
  }
}
