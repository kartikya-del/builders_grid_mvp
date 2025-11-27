// lib/main.dart
import 'dart:async';
import 'dart:html' as html; // web-only; used to detect query and forward to Supabase
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/auth/login_screen.dart';
import 'screens/tasks_screen.dart';
import 'screens/logs_screen.dart';
import 'screens/profile_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  const supabaseUrl = 'https://dqnlaqxjejaedxtoxllq.supabase.co';
  const supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImRxbmxhcXhqZWphZWR4dG94bGxxIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjM3Mzg4NDksImV4cCI6MjA3OTMxNDg0OX0.tPErUBmWgMU7Rowe-7QtqQzwIhSoHvcpg0PGSYLRRz0';

  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: supabaseAnonKey,
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.pkce,
      autoRefreshToken: true,
    ),
  );

  // ---------- If Google returned an authorization code directly to the client
  // (you'll see ?code=... in the URL), forward that query to Supabase's callback endpoint
  // so Supabase can exchange the code (server-side) and then redirect back to the app
  // with the tokens (hash fragment). This is a dev helper for web.
  final String? rawQuery = html.window.location.search;
  final String query = rawQuery ?? '';
  if (query.isNotEmpty && query.contains('code=')) {
    final supabaseCallback =
        'https://dqnlaqxjejaedxtoxllq.supabase.co/auth/v1/callback';
    html.window.location.href = '$supabaseCallback$query';
    return; // stop initialization because we're redirecting
  }

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({Key? key}) : super(key: key);
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  bool loggedIn = false;
  StreamSubscription<dynamic>? _authSub;

  @override
  void initState() {
    super.initState();
    _initAuth();
  }

  Future<void> _initAuth() async {
    // 1) quick initial check (SDK-version compatible)
    try {
      final session = Supabase.instance.client.auth.currentSession;
      if (session != null) {
        setState(() => loggedIn = true);
      } else {
        final user = Supabase.instance.client.auth.currentUser;
        setState(() => loggedIn = user != null);
      }
    } catch (_) {
      final user = Supabase.instance.client.auth.currentUser;
      setState(() => loggedIn = user != null);
    }

    // 2) poll briefly to catch delayed session parsing after redirect
    const int maxAttempts = 10;
    const Duration interval = Duration(milliseconds: 500); // ~5 seconds total
    for (int i = 0; i < maxAttempts && !loggedIn; i++) {
      await Future.delayed(interval);
      try {
        final session = Supabase.instance.client.auth.currentSession;
        if (session != null) {
          setState(() => loggedIn = true);
          break;
        }
        final user = Supabase.instance.client.auth.currentUser;
        if (user != null) {
          setState(() => loggedIn = true);
          break;
        }
      } catch (_) {
        // ignore and continue
      }
    }

    // 3) attach a defensive/auth-agnostic listener for auth state changes
    _authSub =
        Supabase.instance.client.auth.onAuthStateChange.listen((dynamic ev) {
      dynamic session;
      bool hasSession = false;

      // Pattern A: event object with .session
      try {
        final dyn = ev as dynamic;
        session = dyn.session;
      } catch (_) {
        session = null;
      }

      // Pattern B: ev is a List/tuple [eventName, session]
      if (session == null && ev is List && ev.length >= 2) {
        try {
          session = ev[1];
        } catch (_) {
          session = null;
        }
      }

      // Pattern C: ev is a Map-like object
      if (session == null && ev is Map) {
        try {
          if (ev.containsKey('session')) session = ev['session'];
        } catch (_) {
          // ignore
        }
      }

      // Final: detect token presence in session (object or map)
      if (session != null) {
        try {
          final maybeAccess = (session as dynamic).accessToken ??
              (session as dynamic)['access_token'] ??
              (session as dynamic)['accessToken'];
          if (maybeAccess != null) hasSession = true;
        } catch (_) {
          // If we can't access fields, but session is non-null, assume true
          hasSession = true;
        }
      }

      setState(() => loggedIn = hasSession);
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "Builder's Grid",
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.indigo),
      home: loggedIn ? const HomeScreen() : const LoginScreen(),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({Key? key}) : super(key: key);

  Future<void> _signOut(BuildContext context) async {
    await Supabase.instance.client.auth.signOut();
    if (Navigator.of(context).mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Builder\'s Grid'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Tasks'),
              Tab(text: 'Logs'),
              Tab(text: 'Profile'),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () => _signOut(context),
            ),
          ],
        ),
        body: const TabBarView(
          children: [
            TasksScreen(),
            LogsScreen(),
            ProfileScreen(),
          ],
        ),
      ),
    );
  }
}
