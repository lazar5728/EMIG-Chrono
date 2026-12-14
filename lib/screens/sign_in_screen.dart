import 'dart:io';

import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/local_auth_service.dart';
import '../theme.dart';
import '../widgets/emig_logo.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({
    super.key,
    required this.authService,
    required this.onSignedIn,
  });

  final LocalAuthService authService;
  final ValueChanged<AppUser> onSignedIn;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  static const _classes = <String, String>{
    'm1-oigl': 'M1 OIGL',
    'l3-oigl': 'L3 OIGL',
    'l2-oigl': 'L2 OIGL',
  };

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _selectedClassId;
  bool _isRegistering = false;
  bool _isBusy = false;
  String? _errorMessage;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });
    try {
      if (_isRegistering) {
        final classId = _selectedClassId;
        if (classId == null) {
          setState(
            () => _errorMessage = 'Choisissez une classe dans la liste.',
          );
          return;
        }
        final user = await widget.authService.registerStudent(
          name: _name.text,
          email: _email.text,
          password: _password.text,
          classId: classId,
          className: _classes[classId]!,
        );
        widget.onSignedIn(user);
      } else {
        final user = await widget.authService.signIn(
          email: _email.text,
          password: _password.text,
        );
        widget.onSignedIn(user);
      }
    } on LocalAuthException catch (error) {
      setState(() => _errorMessage = error.message);
    } on FileSystemException catch (error) {
      setState(
        () => _errorMessage =
            'Impossible d’accéder au fichier local des comptes : ${error.message}',
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const EmigLogo(size: 48),
                      const SizedBox(width: 12),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'EMIG',
                            style: TextStyle(
                              color: EmigTheme.blue,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1,
                            ),
                          ),
                          Text(
                            'EMIG Chrono',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Emploi du temps en direct et cahier de pointage numérique '
                    'de l’École des Mines, de l’Industrie et de la Géologie.',
                    style: TextStyle(color: EmigTheme.muted, height: 1.45),
                  ),
                  const SizedBox(height: 24),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Connexion')),
                      ButtonSegment(value: true, label: Text('Inscription')),
                    ],
                    selected: {_isRegistering},
                    onSelectionChanged: _isBusy
                        ? null
                        : (value) => setState(() {
                            _isRegistering = value.first;
                            _errorMessage = null;
                          }),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    color: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: EmigTheme.outline),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_isRegistering) ...[
                              TextFormField(
                                controller: _name,
                                decoration: const InputDecoration(
                                  labelText: 'Nom complet',
                                  prefixIcon: Icon(Icons.person_outline),
                                ),
                                validator: (value) =>
                                    value == null || value.trim().isEmpty
                                    ? 'Saisissez votre nom.'
                                    : null,
                              ),
                              const SizedBox(height: 12),
                            ],
                            TextFormField(
                              controller: _email,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                labelText: 'Email',
                                hintText: 'prenom.nom@emig.ne',
                                prefixIcon: Icon(Icons.mail_outline),
                              ),
                              validator: (value) =>
                                  value == null || !value.trim().contains('@')
                                  ? 'Saisissez une adresse e-mail valide.'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _password,
                              obscureText: true,
                              decoration: const InputDecoration(
                                labelText: 'Mot de passe',
                                prefixIcon: Icon(Icons.lock_outline),
                              ),
                              validator: (value) =>
                                  value == null || value.length < 6
                                  ? 'Le mot de passe doit contenir 6 caractères minimum.'
                                  : null,
                            ),
                            if (_isRegistering) ...[
                              const SizedBox(height: 12),
                              Autocomplete<String>(
                                initialValue: TextEditingValue(
                                  text: _classes[_selectedClassId] ?? '',
                                ),
                                optionsBuilder: (value) {
                                  final query = value.text.trim().toLowerCase();
                                  return _classes.values.where(
                                    (className) =>
                                        className.toLowerCase().contains(query),
                                  );
                                },
                                onSelected: (className) {
                                  final classId = _classes.entries
                                      .firstWhere(
                                        (entry) => entry.value == className,
                                      )
                                      .key;
                                  setState(() => _selectedClassId = classId);
                                },
                                fieldViewBuilder:
                                    (
                                      context,
                                      controller,
                                      focusNode,
                                      onFieldSubmitted,
                                    ) => TextFormField(
                                      key: const ValueKey(
                                        'registration-class-field',
                                      ),
                                      controller: controller,
                                      focusNode: focusNode,
                                      decoration: const InputDecoration(
                                        labelText: 'Classe',
                                        prefixIcon: Icon(Icons.groups_outlined),
                                        suffixIcon: Icon(Icons.arrow_drop_down),
                                      ),
                                      validator: (_) => _selectedClassId == null
                                          ? 'Sélectionnez une classe dans la liste.'
                                          : null,
                                      onChanged: (value) {
                                        final normalized = value
                                            .trim()
                                            .toLowerCase();
                                        final matches = _classes.entries.where(
                                          (entry) =>
                                              entry.value.toLowerCase() ==
                                              normalized,
                                        );
                                        final classId = matches.isEmpty
                                            ? null
                                            : matches.first.key;
                                        if (_selectedClassId != classId) {
                                          setState(
                                            () => _selectedClassId = classId,
                                          );
                                        }
                                      },
                                      onFieldSubmitted: (_) =>
                                          onFieldSubmitted(),
                                    ),
                              ),
                            ],
                            if (_errorMessage != null) ...[
                              const SizedBox(height: 12),
                              _InlineMessage(
                                icon: Icons.error_outline,
                                color: Theme.of(context).colorScheme.error,
                                message: _errorMessage!,
                              ),
                            ],
                            const SizedBox(height: 18),
                            FilledButton.icon(
                              onPressed: _isBusy ? null : _submit,
                              icon: _isBusy
                                  ? const SizedBox.square(
                                      dimension: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.arrow_forward),
                              label: Text(
                                _isRegistering
                                    ? 'Créer mon compte EMIG'
                                    : 'Se connecter',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InlineMessage extends StatelessWidget {
  const _InlineMessage({
    required this.icon,
    required this.color,
    required this.message,
  });

  final IconData icon;
  final Color color;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(message, style: TextStyle(color: color)),
          ),
        ],
      ),
    );
  }
}
