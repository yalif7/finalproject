import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'user_roles.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    required this.auth,
    required this.roles,
    required this.onSessionAllowed,
  });

  final FirebaseAuth auth;
  final UserRoles roles;
  final ValueChanged<bool> onSessionAllowed;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _managerCode = TextEditingController();
  UserRole _role = UserRole.staff;
  bool _registering = false;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _managerCode.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || !_formKey.currentState!.validate()) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    final email = _email.text.trim();
    final password = _password.text;
    final managerCode = _needsManagerCode ? _managerCode.text.trim() : null;
    widget.onSessionAllowed(false);
    try {
      final credential = await _authenticate(email, password);
      final role = await widget.roles.prepareProfile(
        credential.user!,
        _role,
        managerCode: managerCode,
      );
      if (!mounted) return;
      if (role != _role) {
        setState(() {
          _error = role == null
              ? 'Finish creating your manager account with a signup code.'
              : 'This account has ${role.label.toLowerCase()} access. Select ${role.label} to log in.';
        });
      } else {
        widget.onSessionAllowed(true);
        return;
      }
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      setState(
        () => _error = switch (error.code) {
          'invalid-email' => 'Enter a valid email address.',
          'weak-password' => 'Choose a stronger password.',
          'email-already-in-use' => 'An account already exists for this email.',
          'invalid-credential' ||
          'user-not-found' ||
          'wrong-password' => 'The email or password is incorrect.',
          'user-disabled' => 'This account has been disabled.',
          'network-request-failed' => 'Check your connection and try again.',
          'too-many-requests' => 'Too many attempts. Please try again later.',
          'operation-not-allowed' => 'Email sign-in is currently unavailable.',
          'keychain-error' => 'Could not save your session securely. On macOS, use the iPhone simulator or enable Keychain Sharing in a development-signed build.',
          _ => 'Could not complete your request. Please try again.',
        },
      );
    } on FirebaseException catch (error) {
      if (!mounted) return;
      setState(() {
        _error =
            managerCode != null &&
                (error.code == 'permission-denied' || error.code == 'not-found')
            ? 'This signup code is invalid, expired, or already used.'
            : 'Could not verify your account permissions. Please try again.';
      });
    } finally {
      if (mounted) {
        if (_error != null && widget.auth.currentUser != null) {
          try {
            await widget.auth.signOut();
          } on FirebaseAuthException {
            if (mounted) {
              setState(
                () => _error = 'Could not end this session. Restart the app and try again.',
              );
            }
          }
        }
        if (mounted) setState(() => _submitting = false);
      }
    }
  }

  bool get _needsManagerCode => _registering && _role == UserRole.manager;

  Future<UserCredential> _authenticate(String email, String password) async {
    if (_registering) {
      try {
        return await widget.auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
      } on FirebaseAuthException catch (error) {
        // Firebase Auth and Realtime Database are separate. Retry unfinished manager
        // registration by proving ownership of the account with its password.
        if (!_needsManagerCode || error.code != 'email-already-in-use') rethrow;
      }
    }
    return widget.auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  void _toggleMode() {
    _formKey.currentState!.reset();
    _password.clear();
    _managerCode.clear();
    setState(() {
      _registering = !_registering;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final action = _registering ? 'Create account' : 'Log in';
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: AutofillGroup(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Small Business Inventory Manager',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 24),
                      SegmentedButton<UserRole>(
                        segments: const [
                          ButtonSegment(
                            value: UserRole.staff,
                            label: Text('Staff'),
                          ),
                          ButtonSegment(
                            value: UserRole.manager,
                            label: Text('Manager'),
                          ),
                        ],
                        selected: {_role},
                        onSelectionChanged: _submitting
                            ? null
                            : (selection) {
                                setState(() {
                                  _role = selection.single;
                                  _error = null;
                                  _managerCode.clear();
                                });
                              },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _email,
                        enabled: !_submitting,
                        decoration: const InputDecoration(labelText: 'Email'),
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autocorrect: false,
                        autofillHints: const [AutofillHints.email],
                        validator: (value) =>
                            value == null || !value.trim().contains('@')
                            ? 'Enter a valid email address.'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _password,
                        enabled: !_submitting,
                        decoration: const InputDecoration(
                          labelText: 'Password',
                        ),
                        obscureText: true,
                        textInputAction: _needsManagerCode
                            ? TextInputAction.next
                            : TextInputAction.done,
                        autofillHints: [
                          _registering
                              ? AutofillHints.newPassword
                              : AutofillHints.password,
                        ],
                        onFieldSubmitted: _needsManagerCode
                            ? null
                            : (_) => _submit(),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Enter your password.';
                          }
                          if (_registering && value.length < 6) {
                            return 'Use at least 6 characters.';
                          }
                          return null;
                        },
                      ),
                      if (_needsManagerCode) ...[
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _managerCode,
                          enabled: !_submitting,
                          decoration: const InputDecoration(
                            labelText: 'Manager signup code',
                          ),
                          obscureText: true,
                          autocorrect: false,
                          enableSuggestions: false,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _submit(),
                          validator: (value) =>
                              managerSignupCodePattern.hasMatch(
                                value?.trim() ?? '',
                              )
                              ? null
                              : 'Enter the 32-character manager signup code.',
                        ),
                      ],
                      if (_error case final error?) ...[
                        const SizedBox(height: 12),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            error,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _submitting ? null : _submit,
                        child: Text(
                          _submitting
                              ? 'Please wait…'
                              : '$action as ${_role.label}',
                        ),
                      ),
                      TextButton(
                        onPressed: _submitting ? null : _toggleMode,
                        child: Text(
                          _registering
                              ? 'Already have an account? Log in'
                              : 'New here? Create an account',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
