// lib/screens/auth/login_screen.dart
import 'package:flutter/material.dart';
import '../../services/supabase_service.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Obvious visual change so we can detect whether this file is actually used
      backgroundColor: Colors.deepPurpleAccent,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '*** CUSTOM LOGIN SCREEN ***',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                icon: const Icon(Icons.login),
                label: const Text('Continue with Google'),
                onPressed: () async {
                  try {
                    await SupabaseService().signInWithGoogle();
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Login failed: $e')),
                    );
                  }
                },
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () {
                  final id = SupabaseService().currentUserId();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Current user id: ${id ?? "none"}')),
                  );
                },
                child: const Text('Show current user id'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
