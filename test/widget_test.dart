import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:emig_chrono/data/demo_schedule.dart';
import 'package:emig_chrono/main.dart';
import 'package:emig_chrono/models/app_user.dart';
import 'package:emig_chrono/screens/attendance_screen.dart';
import 'package:emig_chrono/screens/timetable_screen.dart';
import 'package:emig_chrono/services/local_auth_service.dart';

void main() {
  LocalAuthService createAuthService({bool hasAdmin = false}) =>
      _TestLocalAuthService(hasAdmin: hasAdmin);

  Future<void> pumpApp(WidgetTester tester, LocalAuthService service) async {
    await tester.pumpWidget(EmigChronoApp(authService: service));
    await tester.pumpAndSettle();
  }

  testWidgets('first local setup offers Scolarité without demo access', (
    tester,
  ) async {
    final service = createAuthService();
    await pumpApp(tester, service);

    expect(find.text('Créer le compte Scolarité'), findsOneWidget);
    expect(find.text('Inscription'), findsOneWidget);
    expect(
      find.textContaining('premier compte d’administration'),
      findsOneWidget,
    );
    expect(find.textContaining('démonstration'), findsNothing);
  });

  testWidgets('registration offers user roles but not Scolarité', (
    tester,
  ) async {
    final service = createAuthService(hasAdmin: true);
    await pumpApp(tester, service);
    await tester.tap(find.text('Inscription'));
    await tester.pumpAndSettle();

    final roleField = find.byKey(const ValueKey('registration-role-field'));
    await tester.ensureVisible(roleField);
    await tester.tap(roleField);
    await tester.pumpAndSettle();

    expect(find.text('Étudiant'), findsWidgets);
    expect(find.text('Délégué'), findsOneWidget);
    expect(find.text('Enseignant'), findsOneWidget);
    expect(find.text('Scolarité'), findsNothing);

    await tester.tap(find.text('Enseignant').last);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('registration-teacher-field')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('registration-class-field')),
      findsNothing,
    );
  });

  testWidgets('class schedule does not show another class sessions', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TimetableScreen(
            classId: 'm1-oigl',
            className: 'M1 OIGL',
            demoSessions: demoSchedule,
            firebaseReady: false,
          ),
        ),
      ),
    );

    expect(
      find.text('Aucune séance programmée pour cette journée.'),
      findsOneWidget,
    );
    expect(find.text('M. Oumarou Saley'), findsNothing);
  });

  testWidgets('delegate pointage is scoped to the selected class', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AttendanceScreen(
            user: const AppUser(
              id: 'delegate-test',
              name: 'Délégué Test',
              email: 'delegate@emig.ne',
              role: AppRole.delegate,
              classId: 'm1-oigl',
              className: 'M1 OIGL',
            ),
            demoSessions: demoSchedule,
            firebaseReady: false,
          ),
        ),
      ),
    );

    expect(
      find.text('Aucune séance à pointer pour aujourd’hui.'),
      findsOneWidget,
    );
    expect(
      find.text('Aucune matière configurée pour cette classe.'),
      findsOneWidget,
    );
    expect(find.text('M. Oumarou Saley'), findsNothing);
  });
}

class _TestLocalAuthService extends LocalAuthService {
  _TestLocalAuthService({required this.hasAdmin});

  final bool hasAdmin;

  @override
  Future<bool> hasAdminAccount() async => hasAdmin;
}
