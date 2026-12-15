import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../theme.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.user});

  final AppUser user;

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
      if (user.role == AppRole.admin) ...[
        const _InfoTile(
          icon: Icons.admin_panel_settings_outlined,
          title: 'Espace Scolarité',
          subtitle:
              'Gestion locale des séances, des référentiels et des comptes.',
        ),
      ] else ...[
        _InfoTile(
          icon: user.role == AppRole.teacher
              ? Icons.school_outlined
              : Icons.groups_outlined,
          title: user.role == AppRole.teacher
              ? 'Profil enseignant associé'
              : 'Classe / Promotion',
          subtitle: user.role == AppRole.teacher
              ? user.teacherName ?? 'Aucun profil enseignant associé'
              : user.className,
        ),
        if (user.role == AppRole.delegate || user.role == AppRole.student)
          const _InfoTile(
            icon: Icons.notifications_active_outlined,
            title: 'Alertes de classe',
            subtitle: 'Annulations et changements de salle ou d’horaire',
          ),
      ],
    ],
  );
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    elevation: 0,
    child: ListTile(
      leading: Icon(icon, color: EmigTheme.blue),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle),
    ),
  );
}
