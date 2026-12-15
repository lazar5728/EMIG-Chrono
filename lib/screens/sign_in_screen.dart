import 'dart:io';

import 'package:flutter/material.dart';

import '../data/demo_schedule.dart';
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
    'm2-oigl': 'M2 OIGL',
    'm1-oigl': 'M1 OIGL',
    'l3-oigl': 'L3 OIGL',
    'l2-oigl': 'L2 OIGL',
  };
  static final _teachers = <String, String>{
    for (final session in demoSchedule) session.teacherId: session.teacherName,
  };

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _selectedClassId;
  String? _selectedTeacherId;
  AppRole _selectedRole = AppRole.student;
  bool _isRegistering = false;
  bool _isBusy = false;
  bool _accountsLoaded = false;
  bool _accountStoreAvailable = true;
  bool _hasAdmin = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadAccountState();
  }

  Future<void> _loadAccountState() async {
    try {
      final hasAdmin = await widget.authService.hasAdminAccount();
      if (!mounted) return;
      setState(() {
        _hasAdmin = hasAdmin;
        _accountsLoaded = true;
        if (!hasAdmin) {
          _isRegistering = true;
          _selectedRole = AppRole.admin;
        }
      });
    } on LocalAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _accountsLoaded = true;
        _accountStoreAvailable = false;
        _errorMessage = error.message;
      });
    } on FileSystemException catch (error) {
      if (!mounted) return;
      setState(() {
        _accountsLoaded = true;
        _accountStoreAvailable = false;
        _errorMessage =
            'Impossible d’accéder au fichier local des comptes : ${error.message}';
      });
    }
  }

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
        final role = _hasAdmin ? _selectedRole : AppRole.admin;
        final requiresClass =
            role == AppRole.student || role == AppRole.delegate;
        final classId = requiresClass ? _selectedClassId : null;
        final teacherId = role == AppRole.teacher ? _selectedTeacherId : null;
        if (requiresClass && classId == null) {
          setState(
            () => _errorMessage = 'Choisissez une classe dans la liste.',
          );
          return;
        }
        if (_selectedRole == AppRole.teacher && teacherId == null) {
          setState(() => _errorMessage = 'Choisissez votre profil enseignant.');
          return;
        }
        final user = await widget.authService.register(
          name: teacherId == null ? _name.text : _teachers[teacherId]!,
          email: _email.text,
          password: _password.text,
          role: role,
          classId: classId,
          className: classId == null ? null : _classes[classId],
          teacherId: teacherId,
          teacherName: teacherId == null ? null : _teachers[teacherId],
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
                    onSelectionChanged: _isBusy || !_accountsLoaded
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
                              if (!_hasAdmin)
                                const _InlineMessage(
                                  icon: Icons.admin_panel_settings_outlined,
                                  color: EmigTheme.blue,
                                  message:
                                      'Configuration Scolarité : le responsable '
                                      'crée ici le premier compte d’administration '
                                      'de cet appareil avant de le remettre. '
                                      'La première inscription obtient ce rôle; '
                                      'aucun serveur ne vérifie l’identité.',
                                ),
                              if (!_hasAdmin ||
                                  _selectedRole != AppRole.teacher)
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
                            if (_isRegistering && _hasAdmin) ...[
                              const SizedBox(height: 12),
                              DropdownButtonFormField<AppRole>(
                                key: const ValueKey('registration-role-field'),
                                initialValue: _selectedRole,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Rôle',
                                  prefixIcon: Icon(Icons.badge_outlined),
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: AppRole.student,
                                    child: Text('Étudiant'),
                                  ),
                                  DropdownMenuItem(
                                    value: AppRole.delegate,
                                    child: Text('Délégué'),
                                  ),
                                  DropdownMenuItem(
                                    value: AppRole.teacher,
                                    child: Text('Enseignant'),
                                  ),
                                ],
                                onChanged: _isBusy
                                    ? null
                                    : (role) {
                                        if (role == null) return;
                                        setState(() {
                                          _selectedRole = role;
                                          _errorMessage = null;
                                        });
                                      },
                              ),
                              const SizedBox(height: 12),
                              if (_selectedRole == AppRole.student ||
                                  _selectedRole == AppRole.delegate)
                                Autocomplete<String>(
                                  initialValue: TextEditingValue(
                                    text: _classes[_selectedClassId] ?? '',
                                  ),
                                  optionsBuilder: (value) {
                                    final query = value.text
                                        .trim()
                                        .toLowerCase();
                                    return _classes.values.where(
                                      (className) => className
                                          .toLowerCase()
                                          .contains(query),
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
                                          prefixIcon: Icon(
                                            Icons.groups_outlined,
                                          ),
                                          suffixIcon: Icon(
                                            Icons.arrow_drop_down,
                                          ),
                                        ),
                                        validator: (_) =>
                                            _selectedClassId == null
                                            ? 'Sélectionnez une classe dans la liste.'
                                            : null,
                                        onChanged: (value) {
                                          final normalized = value
                                              .trim()
                                              .toLowerCase();
                                          final matches = _classes.entries
                                              .where(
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
                              if (_selectedRole == AppRole.teacher)
                                DropdownButtonFormField<String>(
                                  key: const ValueKey(
                                    'registration-teacher-field',
                                  ),
                                  initialValue: _selectedTeacherId,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Profil enseignant',
                                    prefixIcon: Icon(Icons.school_outlined),
                                  ),
                                  items: [
                                    for (final entry in _teachers.entries)
                                      DropdownMenuItem(
                                        value: entry.key,
                                        child: Text(entry.value),
                                      ),
                                  ],
                                  validator: (value) => value == null
                                      ? 'Choisissez votre profil enseignant.'
                                      : null,
                                  onChanged: (teacherId) => setState(() {
                                    _selectedTeacherId = teacherId;
                                    _errorMessage = null;
                                  }),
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
                              onPressed:
                                  _isBusy ||
                                      !_accountsLoaded ||
                                      !_accountStoreAvailable
                                  ? null
                                  : _submit,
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
                                !_accountsLoaded
                                    ? 'Chargement des comptes…'
                                    : _isRegistering && !_hasAdmin
                                    ? 'Créer le compte Scolarité'
                                    : _isRegistering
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
