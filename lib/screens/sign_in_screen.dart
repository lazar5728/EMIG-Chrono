import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/auth_service.dart';
import '../theme.dart';
import '../widgets/emig_logo.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({
    super.key,
    required this.firebaseReady,
    required this.onSignedIn,
  });

  final bool firebaseReady;
  final ValueChanged<AppUser> onSignedIn;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _enrollmentCode = TextEditingController();
  AppRole _role = AppRole.student;
  bool _isRegistering = false;
  bool _isBusy = false;
  String? _errorMessage;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _enrollmentCode.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });
    try {
      if (!widget.firebaseReady) {
        _continueWithDemo();
      } else if (_isRegistering) {
        if (_role != AppRole.student) {
          throw FirebaseAuthException(
            code: 'role-assignment-required',
            message:
                'Seuls les comptes étudiants peuvent s’inscrire. '
                'La scolarité attribue les autres rôles.',
          );
        }
        final user = await AuthService().registerStudent(
          name: _name.text,
          email: _email.text,
          password: _password.text,
          enrollmentCode: _enrollmentCode.text,
          classId: 'm2-oigl',
        );
        widget.onSignedIn(user);
      } else {
        final user = await AuthService().signIn(
          email: _email.text,
          password: _password.text,
        );
        widget.onSignedIn(user);
      }
    } on FirebaseAuthException catch (error) {
      setState(() => _errorMessage = error.message ?? _authError(error.code));
    } on FirebaseException catch (error) {
      setState(() => _errorMessage = 'Erreur Firebase : ${error.message}');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _continueWithDemo() {
    final name = _name.text.trim().isNotEmpty ? _name.text.trim() : _role.label;
    widget.onSignedIn(
      AppUser(
        id: 'demo-${_role.name}',
        name: name,
        email: _email.text.trim().isEmpty ? 'demo@emig.ne' : _email.text.trim(),
        role: _role,
      ),
    );
  }

  String _authError(String code) => switch (code) {
    'invalid-email' => 'Adresse e-mail invalide.',
    'invalid-credential' ||
    'wrong-password' ||
    'user-not-found' => 'Adresse e-mail ou mot de passe incorrect.',
    'email-already-in-use' => 'Cette adresse e-mail est déjà utilisée.',
    'weak-password' => 'Choisissez un mot de passe plus robuste.',
    _ => 'Connexion impossible. Vérifiez vos identifiants et réessayez.',
  };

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
                            'EMIG · M2 OIGL',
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
                      const Spacer(),
                      _StatusPill(
                        icon: widget.firebaseReady
                            ? Icons.cloud_done_outlined
                            : Icons.cloud_off_outlined,
                        label: widget.firebaseReady ? 'En ligne' : 'Démo',
                        color: widget.firebaseReady
                            ? EmigTheme.green
                            : EmigTheme.amber,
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
                            if (!_isRegistering) ...[
                              const Text(
                                'Profil d’accès',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: AppRole.values
                                    .map(
                                      (role) => ChoiceChip(
                                        label: Text(role.label),
                                        selected: _role == role,
                                        onSelected: (selected) {
                                          if (selected) {
                                            setState(() => _role = role);
                                          }
                                        },
                                      ),
                                    )
                                    .toList(),
                              ),
                              const SizedBox(height: 14),
                            ],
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
                                labelText: 'E-mail institutionnel',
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
                              const InputDecorator(
                                decoration: InputDecoration(
                                  labelText: 'Classe / Promotion',
                                  prefixIcon: Icon(Icons.groups_outlined),
                                ),
                                child: Text('M2 OIGL (2026–2027)'),
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _enrollmentCode,
                                decoration: const InputDecoration(
                                  labelText: 'Code d’inscription de la classe',
                                  prefixIcon: Icon(Icons.key_outlined),
                                ),
                                validator: (value) =>
                                    _isRegistering &&
                                        (value == null || value.length < 6)
                                    ? 'Saisissez le code communiqué par la scolarité.'
                                    : null,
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
                                    : widget.firebaseReady
                                    ? 'Se connecter avec Firebase'
                                    : 'Continuer en mode démonstration',
                              ),
                            ),
                            if (!widget.firebaseReady) ...[
                              const SizedBox(height: 10),
                              const Text(
                                'Données fictives · Configurez Firebase pour '
                                'activer les comptes et la synchronisation.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: EmigTheme.muted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        size: 18,
                        color: EmigTheme.blue,
                      ),
                      Text(
                        'Accès protégé par rôle · Firestore hors ligne',
                        style: TextStyle(color: EmigTheme.muted, fontSize: 12),
                      ),
                    ],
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

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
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
