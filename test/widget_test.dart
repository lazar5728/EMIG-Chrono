import 'package:flutter_test/flutter_test.dart';

import 'package:emig_chrono/main.dart';

void main() {
  testWidgets('sign-in screen has no demo access option', (tester) async {
    await tester.pumpWidget(const EmigChronoApp());

    expect(find.text('Se connecter'), findsOneWidget);
    expect(find.text('Inscription'), findsOneWidget);
    expect(find.textContaining('démonstration'), findsNothing);
  });
}
