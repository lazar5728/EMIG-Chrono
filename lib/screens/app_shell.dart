import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import '../data/demo_schedule.dart';
import '../models/app_user.dart';
import '../models/scheduled_session.dart';
import '../services/schedule_repository.dart';
import '../widgets/emig_logo.dart';
import 'admin_screen.dart';
import 'attendance_screen.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';
import 'timetable_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.user,
    required this.firebaseReady,
    required this.onSignOut,
  });

  final AppUser user;
  final bool firebaseReady;
  final Future<void> Function() onSignOut;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();
  late List<ScheduledSession> _demoSessions;
  StreamSubscription<String>? _registrationSubscription;
  StreamSubscription<RemoteMessage>? _messageSubscription;
  int _selectedTab = 0;

  @override
  void initState() {
    super.initState();
    _demoSessions = List.of(demoSchedule);
    if (widget.firebaseReady &&
        (widget.user.role == AppRole.student ||
            widget.user.role == AppRole.delegate)) {
      _listenForRegistration();
      _messageSubscription = FirebaseMessaging.onMessage.listen((message) {
        if (!mounted) return;
        final title = message.notification?.title ?? 'Emploi du temps modifié';
        final body = message.notification?.body;
        _scaffoldMessengerKey.currentState?.showSnackBar(
          SnackBar(content: Text(body == null ? title : '$title · $body')),
        );
      });
      _subscribeToClass();
    }
  }

  void _listenForRegistration() {
    _registrationSubscription = FirebaseMessaging.instance.onRegistered.listen((
      token,
    ) async {
      try {
        await ScheduleRepository().saveRegistrationToken(
          userId: widget.user.id,
          token: token,
        );
      } on FirebaseException catch (error) {
        if (mounted) _showNotificationError(error.message);
      }
    });
  }

  Future<void> _subscribeToClass() async {
    try {
      await ScheduleRepository().registerForClassAlerts(
        userId: widget.user.id,
        classId: widget.user.classId,
      );
    } on FirebaseException catch (error) {
      if (mounted) _showNotificationError(error.message);
    } on StateError catch (error) {
      if (mounted) _showNotificationError(error.message);
    }
  }

  void _showNotificationError(String? message) {
    _scaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Text(
          'Abonnement aux alertes impossible${message == null ? '.' : ' : $message'}',
        ),
      ),
    );
  }

  @override
  void dispose() {
    _registrationSubscription?.cancel();
    _messageSubscription?.cancel();
    super.dispose();
  }

  List<Widget> get _pages => switch (widget.user.role) {
    AppRole.student => [
      TimetableScreen(
        classId: widget.user.classId,
        className: widget.user.className,
        demoSessions: _demoSessions,
        firebaseReady: widget.firebaseReady,
      ),
      NotificationsScreen(
        classId: widget.user.classId,
        firebaseReady: widget.firebaseReady,
      ),
    ],
    AppRole.delegate => [
      TimetableScreen(
        classId: widget.user.classId,
        className: widget.user.className,
        demoSessions: _demoSessions,
        firebaseReady: widget.firebaseReady,
      ),
      AttendanceScreen(
        user: widget.user,
        demoSessions: _demoSessions,
        firebaseReady: widget.firebaseReady,
      ),
      ProfileScreen(user: widget.user, firebaseReady: widget.firebaseReady),
    ],
    AppRole.teacher => [
      TimetableScreen(
        classId: widget.user.classId,
        className: widget.user.className,
        teacherId: _demoTeacherId(widget.user),
        demoSessions: _demoSessions,
        firebaseReady: widget.firebaseReady,
      ),
      ProfileScreen(user: widget.user, firebaseReady: widget.firebaseReady),
    ],
    AppRole.admin => [
      AdminScreen(
        demoSessions: _demoSessions,
        firebaseReady: widget.firebaseReady,
        onSessionChanged: (session) {
          setState(() {
            final index = _demoSessions.indexWhere(
              (item) => item.id == session.id,
            );
            if (index == -1) {
              _demoSessions.add(session);
            } else {
              _demoSessions[index] = session;
            }
          });
        },
      ),
      TimetableScreen(
        classId: 'm2-oigl',
        className: 'M2 OIGL',
        demoSessions: _demoSessions,
        firebaseReady: widget.firebaseReady,
      ),
    ],
  };

  String _demoTeacherId(AppUser user) {
    if (widget.firebaseReady) return user.id;
    final normalized = user.email.toLowerCase();
    if (normalized.contains('mahamane')) return 'teacher-mahamane';
    if (normalized.contains('ibrahim')) return 'teacher-ibrahim';
    if (normalized.contains('aissatou')) return 'teacher-aissatou';
    return 'teacher-saley';
  }

  List<({String label, IconData icon})> get _destinations =>
      switch (widget.user.role) {
        AppRole.student => [
          (label: 'Emploi', icon: Icons.calendar_month_outlined),
          (label: 'Alertes', icon: Icons.notifications_none),
        ],
        AppRole.delegate => [
          (label: 'Emploi', icon: Icons.calendar_month_outlined),
          (label: 'Pointage', icon: Icons.fact_check_outlined),
          (label: 'Profil', icon: Icons.person_outline),
        ],
        AppRole.teacher => [
          (label: 'Mes cours', icon: Icons.school_outlined),
          (label: 'Profil', icon: Icons.person_outline),
        ],
        AppRole.admin => [
          (label: 'Gestion', icon: Icons.tune),
          (label: 'Emploi', icon: Icons.calendar_month_outlined),
        ],
      };

  @override
  Widget build(BuildContext context) {
    final destinations = _destinations;
    return ScaffoldMessenger(
      key: _scaffoldMessengerKey,
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 16,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'EMIG Chrono',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              Text(
                '${widget.user.role.label} · ${widget.user.className}',
                style: const TextStyle(fontSize: 12, color: Colors.white70),
              ),
            ],
          ),
          leadingWidth: 62,
          leading: const Padding(
            padding: EdgeInsets.only(left: 14),
            child: EmigLogo(size: 44, background: Colors.white, padding: 3),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Center(
                child: Tooltip(
                  message: widget.firebaseReady
                      ? 'Synchronisation Firestore activée'
                      : 'Mode démonstration, données fictives',
                  child: Icon(
                    widget.firebaseReady
                        ? Icons.cloud_done_outlined
                        : Icons.cloud_off_outlined,
                  ),
                ),
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Compte',
              onSelected: (value) async {
                if (value == 'logout') await widget.onSignOut();
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'logout',
                  child: Row(
                    children: [
                      const Icon(Icons.logout),
                      const SizedBox(width: 10),
                      Text(
                        widget.firebaseReady
                            ? 'Se déconnecter'
                            : 'Quitter la démonstration',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        body: IndexedStack(index: _selectedTab, children: _pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedTab,
          onDestinationSelected: (index) =>
              setState(() => _selectedTab = index),
          destinations: [
            for (final item in destinations)
              NavigationDestination(icon: Icon(item.icon), label: item.label),
          ],
        ),
      ),
    );
  }
}
