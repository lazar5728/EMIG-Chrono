import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../theme.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({
    super.key,
    required this.classId,
    required this.firebaseReady,
  });

  final String classId;
  final bool firebaseReady;

  @override
  Widget build(BuildContext context) {
    if (!firebaseReady) {
      if (classId != 'm2-oigl') {
        return const _NotificationList(items: []);
      }
      return const _NotificationList(
        items: [
          _NotificationItem(
            type: 'Séance annulée',
            title: 'Sécurité des Systèmes (14:30)',
            body:
                'La séance de Pr. Ibrahim prévue en Salle 105 est annulée. '
                'Un rattrapage sera programmé.',
            age: '',
            color: EmigTheme.red,
            icon: Icons.event_busy_outlined,
          ),
          _NotificationItem(
            type: 'Changement de salle',
            title: 'Architecture Cloud & Firebase',
            body: 'Le cours de 10:15 est déplacé de Amphi B vers la Salle 204.',
            age: '',
            color: EmigTheme.amber,
            icon: Icons.swap_horiz,
          ),
          _NotificationItem(
            type: 'Rappel 15 min',
            title: 'Développement Mobile Flutter',
            body: 'Votre cours commence bientôt en Salle 102.',
            age: '08:00',
            color: EmigTheme.green,
            icon: Icons.alarm_outlined,
          ),
        ],
      );
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('notifications')
          .where('classId', isEqualTo: classId)
          .orderBy('createdAt', descending: true)
          .limit(30)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Le fil des notifications est indisponible. '
                'Les notifications push restent actives.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snapshot.data!.docs.map((document) {
          final data = document.data();
          final type = data['type'] as String? ?? 'Modification';
          final cancelled = type == 'cancelled';
          final moved = type == 'room_changed' || type == 'rescheduled';
          return _NotificationItem(
            type: cancelled
                ? 'Séance annulée'
                : moved
                ? 'Séance modifiée'
                : 'Information',
            title: data['title'] as String? ?? 'Emploi du temps mis à jour',
            body: data['body'] as String? ?? '',
            age: _relativeTime(data['createdAt']),
            color: cancelled
                ? EmigTheme.red
                : moved
                ? EmigTheme.amber
                : EmigTheme.blue,
            icon: cancelled
                ? Icons.event_busy_outlined
                : moved
                ? Icons.swap_horiz
                : Icons.notifications_outlined,
          );
        }).toList();
        return _NotificationList(items: items);
      },
    );
  }

  String _relativeTime(Object? value) {
    if (value is! Timestamp) return 'À l’instant';
    final minutes = DateTime.now().difference(value.toDate()).inMinutes;
    if (minutes < 1) return 'À l’instant';
    if (minutes < 60) return 'Il y a $minutes min';
    final hours = minutes ~/ 60;
    return 'Il y a $hours h';
  }
}

class _NotificationItem {
  const _NotificationItem({
    required this.type,
    required this.title,
    required this.body,
    required this.age,
    required this.color,
    required this.icon,
  });

  final String type;
  final String title;
  final String body;
  final String age;
  final Color color;
  final IconData icon;
}

class _NotificationList extends StatelessWidget {
  const _NotificationList({required this.items});

  final List<_NotificationItem> items;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Text(
        'Alertes & notifications',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 6),
      const Text(
        'Les changements de votre classe apparaissent ici.',
        style: TextStyle(color: EmigTheme.muted),
      ),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: EmigTheme.greenContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          children: [
            Icon(Icons.notifications_active_outlined, color: EmigTheme.green),
            SizedBox(width: 9),
            Expanded(
              child: Text(
                'Alertes ciblées · seuls les étudiants de votre classe sont concernés.',
                style: TextStyle(
                  color: Color(0xFF14532D),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      if (items.isEmpty)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Aucune notification pour le moment.',
            textAlign: TextAlign.center,
          ),
        ),
      for (final item in items) ...[
        Card(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: item.color.withValues(alpha: 0.6)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(item.icon, size: 18, color: item.color),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        item.type,
                        style: TextStyle(
                          color: item.color,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    if (item.age.isNotEmpty)
                      Text(
                        item.age,
                        style: const TextStyle(
                          color: EmigTheme.muted,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  item.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  item.body,
                  style: const TextStyle(
                    color: EmigTheme.muted,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
      ],
    ],
  );
}
