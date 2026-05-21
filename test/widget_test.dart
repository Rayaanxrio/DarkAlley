// This is a basic Flutter widget test for the DarkAlley game.

import 'package:flutter_test/flutter_test.dart';
import 'package:dark_alley/main.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const App());

    // Verify that the loading screen appears.
    expect(find.text('INITIALIZING...'), findsOneWidget);
  });
}
