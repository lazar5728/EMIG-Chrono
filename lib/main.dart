import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'models/app_user.dart';
import 'screens/app_shell.dart';
import 'screens/sign_in_screen.dart';
import 'services/auth_service.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var firebaseReady = false;
  try {
    final options = firebaseOptionsFromEnvironment();
    if (options != null) {
      await Firebase.initializeApp(options: options);
      firebaseReady = true;
    }
  } on FirebaseException catch (error) {
    debugPrint('Firebase indisponible : ${error.code}');
  } on StateError catch (error) {
    debugPrint('Firebase indisponible : $error');
  }
  runApp(EmigChronoApp(firebaseReady: firebaseReady));
}

class EmigChronoApp extends StatefulWidget {
  const EmigChronoApp({super.key, required this.firebaseReady});

  final bool firebaseReady;

  @override
  State<EmigChronoApp> createState() => _EmigChronoAppState();
}

class _EmigChronoAppState extends State<EmigChronoApp> {
  AppUser? _user;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EMIG Chrono',
      debugShowCheckedModeBanner: false,
      theme: EmigTheme.light,
      home: _user == null
          ? SignInScreen(
              firebaseReady: widget.firebaseReady,
              onSignedIn: (user) => setState(() => _user = user),
            )
          : AppShell(
              user: _user!,
              firebaseReady: widget.firebaseReady,
              onSignOut: () async {
                if (widget.firebaseReady) {
                  await AuthService().signOut();
                }
                if (mounted) setState(() => _user = null);
              },
            ),
    );
  }
}
