// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:emig_chrono/main.dart';

void main() {
  testWidgets('student can enter the schedule from sign-in', (tester) async {
    await tester.pumpWidget(const EmigChronoApp(firebaseReady: false));
    expect(find.text('Démo'), findsNothing);
    expect(find.textContaining('Données fictives'), findsNothing);
    expect(find.textContaining('Accès protégé'), findsNothing);
    await tester.enterText(
      find.byType(TextFormField).first,
      'etudiant@emig.ne',
    );
    await tester.enterText(find.byType(TextFormField).last, 'emig-demo');
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();

    expect(find.text('Lundi 7 décembre'), findsOneWidget);
    expect(find.text('Développement Mobile Flutter'), findsOneWidget);
    expect(find.text('Démo hors ligne'), findsNothing);
    expect(find.text('Cache Firestore actif'), findsNothing);

    await tester.tap(find.text('Semaine'));
    await tester.pumpAndSettle();
    expect(find.text('SÉMÉMA'), findsNothing);
    expect(find.text('LUNDI\n07 DÉC'), findsOneWidget);
    expect(find.text('ANNULÉ'), findsOneWidget);
  });

  testWidgets('administration refuses a room conflict', (tester) async {
    await tester.pumpWidget(const EmigChronoApp(firebaseReady: false));
    await tester.tap(find.text('Scolarité'));
    await tester.enterText(
      find.byType(TextFormField).first,
      'scolarite@emig.ne',
    );
    await tester.enterText(find.byType(TextFormField).last, 'emig-demo');
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Créer la séance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Créer la séance'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Salle 102 est déjà occupée'), findsOneWidget);
  });

  testWidgets('registration offers only the selected OIGL classes', (
    tester,
  ) async {
    await tester.pumpWidget(const EmigChronoApp(firebaseReady: false));
    await tester.tap(find.text('Inscription'));
    await tester.pumpAndSettle();

    expect(find.text('Email'), findsOneWidget);
    final classField = find.byKey(const ValueKey('registration-class-field'));
    await tester.enterText(classField, 'l3');
    await tester.pumpAndSettle();

    expect(find.text('L3 OIGL'), findsOneWidget);
    await tester.tap(find.text('L3 OIGL'));
    await tester.pumpAndSettle();

    expect(find.text('M1 OIGL'), findsNothing);
    expect(find.text('L2 OIGL'), findsNothing);
    expect(find.text('Code'), findsOneWidget);
  });
}
