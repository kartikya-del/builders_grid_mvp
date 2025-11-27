// lib/screens/auth/login_screen.dart
import 'package:flutter/material.dart';
import '../../services/auth_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({Key? key}) : super(key: key);

  @override
  _LoginScreenState createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _auth = AuthService();
  bool _loading = false;
  String? _error;

 Future<void> _signIn() async {
  setState(() {
    _loading = true;
    _error = null;
  });

  try {
    final res = await _auth.signIn(
      email: _emailCtrl.text.trim(),
      password: _passCtrl.text,
    );

    // AuthResponse in new SDK exposes: res.session and res.user
    final session = res.session;
    final user = res.user;

    if (session == null && user == null) {
      setState(() {
        _error = 'Invalid email or password.';
      });
      return;
    }

    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed('/home');

  } catch (e) {
    setState(() {
      _error = e.toString();
    });
  } finally {
    if (mounted) {
      setState(() {
        _loading = false;
      });
    }
  }
}


  void _gotoSignUp() {
    Navigator.of(context).pushNamed('/signup');
  }

  Future<void> _forgotPassword() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty) {
      setState(() {
        _error = 'Enter email to reset password';
      });
      return;
    }
    try {
      await _auth.resetPassword(email);
      setState(() {
        _error = 'Password reset email sent if the account exists.';
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
      });
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sign in')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            const SizedBox(height: 8),
            TextField(
              controller: _emailCtrl,
              decoration: const InputDecoration(labelText: 'Email'),
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _passCtrl,
              decoration: const InputDecoration(labelText: 'Password'),
              obscureText: true,
            ),
            const SizedBox(height: 16),
            if (_error != null) ...[
              Text(_error!, style: const TextStyle(color: Colors.red)),
              const SizedBox(height: 8),
            ],
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _loading ? null : _signIn,
                child: _loading
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Sign in'),
              ),
            ),
            TextButton(onPressed: () => _forgotPassword(), child: const Text('Forgot password?')),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text("Don't have an account? "),
                TextButton(onPressed: _gotoSignUp, child: const Text('Create account')),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Google sign-in is temporarily disabled.', style: TextStyle(color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}
