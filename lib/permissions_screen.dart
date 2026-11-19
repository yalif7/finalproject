import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'user_roles.dart';

class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({
    super.key,
    required this.roles,
    required this.currentUid,
  });

  final UserRoles roles;
  final String currentUid;

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen> {
  late final _users = widget.roles.watchUsers();
  bool _saving = false;

  Future<void> _changeRole(UserProfile user, UserRole role) async {
    setState(() => _saving = true);
    try {
      await widget.roles.changeRole(user, role);
    } on StateError {
      _showError('This role changed before your update. Try again.');
    } on FirebaseException {
      _showError(
        'Could not update permissions. Check your access and connection.',
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<UserProfile>?>(
      stream: _users,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Could not load user permissions.'));
        }
        final users = snapshot.data;
        if (users == null) {
          return Center(
            child:
                snapshot.connectionState == ConnectionState.waiting || _saving
                ? const CircularProgressIndicator()
                : const Text('Connect to the internet to view permissions.'),
          );
        }

        return ListView.builder(
          itemCount: users.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return const ListTile(title: Text('Manage user permissions'));
            }
            final user = users[index - 1];
            final isSelf = user.uid == widget.currentUid;
            return ListTile(
              title: Text(user.email),
              subtitle: Text(
                isSelf ? '${user.role.label} (you)' : user.role.label,
              ),
              trailing: isSelf
                  ? null
                  : PopupMenuButton<UserRole>(
                      enabled: !_saving,
                      tooltip: 'Change role for ${user.email}',
                      onSelected: (role) => _changeRole(user, role),
                      itemBuilder: (context) => [
                        for (final role in UserRole.values)
                          if (role != user.role)
                            PopupMenuItem(
                              value: role,
                              child: Text('Make ${role.label.toLowerCase()}'),
                            ),
                      ],
                    ),
            );
          },
        );
      },
    );
  }
}
