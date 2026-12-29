import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/vitals_validators.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';

/// Creates a patient login. ASHA logins come from the AMMA administrator.
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await AuthService().signUpPatient(
        name: _name.text,
        email: _email.text,
        password: _password.text,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = switch (e) {
          FirebaseAuthException(code: 'email-already-in-use') =>
            'This email already has an account. Go back and log in.',
          FirebaseAuthException(code: 'weak-password') =>
            'Choose a longer password.',
          FirebaseAuthException(code: 'invalid-email') =>
            'Check the email address.',
          FirebaseAuthException(code: 'network-request-failed') =>
            'No internet. Connect and try again.',
          _ => 'Could not create the account. Please try again.',
        };
      });
      return;
    }
    // The account exists now. A wrong code can be corrected on the dashboard.
    String? codeProblem;
    if (_code.text.trim().isNotEmpty) {
      try {
        await FirestoreService().linkPatientWithCode(_code.text);
      } on ArgumentError catch (e) {
        codeProblem = '${e.message}';
      } catch (_) {
        codeProblem = 'Could not use the code. Enter it again on this page.';
      }
    }
    if (!mounted) return;
    if (codeProblem != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(codeProblem)));
    }
    Navigator.pushNamedAndRemoveUntil(
        context, '/patient-dashboard', (route) => false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Create your account')),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 16, 28, 28),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'For mothers. ASHA workers get their login from the AMMA '
                    'administrator.',
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _name,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.person_outline),
                      hintText: 'Your name',
                    ),
                    validator: Validators.required,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.email_outlined),
                      hintText: 'Email',
                    ),
                    validator: (v) =>
                        (v ?? '').contains('@') ? null : 'Enter your email',
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _password,
                    obscureText: true,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.lock_outline),
                      hintText: 'Password (8 or more characters)',
                    ),
                    validator: (v) => (v ?? '').length < 8
                        ? 'Use 8 or more characters'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _code,
                    textCapitalization: TextCapitalization.characters,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.key_outlined),
                      hintText: 'Code from your ASHA',
                      helperText: 'No code yet? You can enter it later.',
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.riskHigh,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 28),
                  ElevatedButton(
                    onPressed: _saving ? null : _create,
                    child: Text(_saving ? 'PLEASE WAIT' : 'CREATE ACCOUNT'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
