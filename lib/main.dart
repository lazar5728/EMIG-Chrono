import 'package:flutter/material.dart';

import 'models/app_user.dart';
import 'screens/app_shell.dart';
import 'screens/sign_in_screen.dart';
import 'services/local_auth_service.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const EmigChronoApp());
}

class EmigChronoApp extends StatefulWidget {
  const EmigChronoApp({super.key, this.authService});

  final LocalAuthService? authService;

  @override
  State<EmigChronoApp> createState() => _EmigChronoAppState();
}

class _EmigChronoAppState extends State<EmigChronoApp> {
  late final LocalAuthService _authService =
      widget.authService ?? LocalAuthService();
  AppUser? _user;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EMIG Chrono',
      debugShowCheckedModeBanner: false,
      theme: EmigTheme.light,
      home: _user == null
          ? SignInScreen(
              authService: _authService,
              onSignedIn: (user) => setState(() => _user = user),
            )
          : AppShell(
              user: _user!,
              firebaseReady: false,
              authService: _authService,
              onSignOut: () async {
                if (mounted) setState(() => _user = null);
              },
            ),
    );
  }
}
