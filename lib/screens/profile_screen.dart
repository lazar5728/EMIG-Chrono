import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../theme.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.user,
    required this.firebaseReady,
  });

  final AppUser user;
  final bool firebaseReady;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Card(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: EmigTheme.outline),
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              CircleAvatar(
                radius: 27,
                backgroundColor: EmigTheme.blue,
                child: Text(
                  user.name.isEmpty ? 'E' : user.name[0].toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      user.role.label,
                      style: const TextStyle(color: EmigTheme.blue),
                    ),
                    Text(
                      user.email,
                      style: const TextStyle(
                        color: EmigTheme.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      _InfoTile(
        icon: Icons.groups_outlined,
        title: 'Classe / Promotion',
        subtitle: user.className,
      ),
      _InfoTile(
        icon: firebaseReady ? Icons.cloud_done_outlined : Icons.cloud_off,
        title: 'Synchronisation',
        subtitle: firebaseReady
            ? 'Firestore activé · cache hors ligne'
            : 'Mode démonstration · données fictives',
        iconColor: firebaseReady ? EmigTheme.green : EmigTheme.amber,
      ),
      const _InfoTile(
        icon: Icons.notifications_active_outlined,
        title: 'Alertes de classe',
        subtitle: 'Annulations et changements de salle ou d’horaire',
      ),
    ],
  );
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.iconColor = EmigTheme.blue,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color iconColor;

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    elevation: 0,
    child: ListTile(
      leading: Icon(icon, color: iconColor),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle),
    ),
  );
}
