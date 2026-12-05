import 'package:flutter/material.dart';

import '../models/user_role.dart';
import '../services/error_messages.dart';
import '../services/user_repository.dart';

const Color _kPrimary = Color(0xFF087F78);
const Color _kNavy = Color(0xFF172B4D);
const Color _kError = Color(0xFFD94B4B);
const Color _kCleaning = Color(0xFFE69A27);

/// Lets only accounts with a valid role (`admin` or `nurse`) through.
///
/// Reads the role of [uid] from Firestore and shows a loading state, a clear
/// error (with retry) or an "account not activated" message, always with a
/// sign-out button. Once the role is valid it builds [builder].
class RoleGate extends StatefulWidget {
  const RoleGate({
    super.key,
    required this.uid,
    required this.roleSource,
    required this.onSignOut,
    required this.builder,
    this.email,
  });

  final String uid;
  final String? email;
  final RoleSource roleSource;
  final Future<void> Function() onSignOut;
  final Widget Function(BuildContext context, UserRole role) builder;

  @override
  State<RoleGate> createState() => _RoleGateState();
}

class _RoleGateState extends State<RoleGate> {
  late Stream<UserRole?> _roleStream;
  bool _signingOut = false;

  @override
  void initState() {
    super.initState();
    _roleStream = widget.roleSource.streamRole(widget.uid);
  }

  @override
  void didUpdateWidget(RoleGate oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.uid != widget.uid) {
      _roleStream = widget.roleSource.streamRole(widget.uid);
    }
  }

  void _retry() {
    setState(() {
      _roleStream = widget.roleSource.streamRole(widget.uid);
    });
  }

  Future<void> _signOut() async {
    if (_signingOut) return;

    setState(() => _signingOut = true);

    try {
      await widget.onSignOut();
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not sign out. Please try again.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _signingOut = false);
      }
    }
  }

  Widget _signOutButton() {
    return OutlinedButton(
      onPressed: _signingOut ? null : _signOut,
      child: const Text('Sign out'),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UserRole?>(
      stream: _roleStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _GateScaffold(
            icon: Icons.error_outline,
            iconColor: _kError,
            title: 'Account check failed',
            message: roleErrorMessage(snapshot.error),
            email: widget.email,
            actions: [
              FilledButton(
                onPressed: _retry,
                style: FilledButton.styleFrom(backgroundColor: _kPrimary),
                child: const Text('Try again'),
              ),
              _signOutButton(),
            ],
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return _GateScaffold(
            showProgress: true,
            title: 'Verifying your account...',
            message: 'This usually takes a moment.',
            email: widget.email,
            actions: [_signOutButton()],
          );
        }

        final role = snapshot.data;

        if (role == null) {
          return _GateScaffold(
            icon: Icons.lock_outline,
            iconColor: _kCleaning,
            title: 'Account not activated',
            message: 'Your account has no role assigned yet. '
                'Contact an administrator to activate it.',
            email: widget.email,
            actions: [_signOutButton()],
          );
        }

        return widget.builder(context, role);
      },
    );
  }
}

class _GateScaffold extends StatelessWidget {
  const _GateScaffold({
    required this.title,
    required this.message,
    required this.actions,
    this.icon = Icons.local_hospital_rounded,
    this.iconColor = _kPrimary,
    this.showProgress = false,
    this.email,
  });

  final String title;
  final String message;
  final List<Widget> actions;
  final IconData icon;
  final Color iconColor;
  final bool showProgress;
  final String? email;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              elevation: 2,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (showProgress)
                      const Center(
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else
                      Icon(icon, color: iconColor, size: 56),
                    const SizedBox(height: 16),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: _kNavy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.black54),
                    ),
                    if (email != null && email!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        email!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black45,
                        ),
                      ),
                    ],
                    for (final action in actions) ...[
                      const SizedBox(height: 12),
                      action,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}