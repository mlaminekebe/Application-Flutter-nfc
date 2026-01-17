import 'package:flutter_test/flutter_test.dart';

import 'package:nfc_flutter/main.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    expect(find.text('Gestion Étudiants NFC'), findsOneWidget);
  });
}
