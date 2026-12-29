import 'package:flutter/material.dart';

import '../../services/auth_service.dart';

/// First screen: signed-in people go to their own dashboard, others to login.
class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    var route = '/login';
    try {
      // Waits for a saved login: right after a page reload it is not ready.
      final user = await AuthService()
          .authStateChanges
          .first
          .timeout(const Duration(seconds: 10));
      if (user != null) {
        final role = await AuthService()
            .getCurrentUserRole()
            .timeout(const Duration(seconds: 10));
        if (role != null) route = '/$role-dashboard';
      }
    } catch (_) {
      // Logging in shows what is wrong.
    }
    if (mounted) Navigator.pushReplacementNamed(context, route);
  }

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}
