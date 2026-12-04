import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:namer_app/main.dart';

void main() {
  testWidgets('Like a word pair and see it in Favorites', (tester) async {
    await tester.pumpWidget(const MyApp());

    // Home page shows the buttons.
    expect(find.text('Like'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);

    // Like the current pair, then open the Favorites page.
    await tester.tap(find.text('Like'));
    await tester.pump();
    await tester.tap(find.descendant(
      of: find.byType(NavigationRail),
      matching: find.byIcon(Icons.favorite),
    ));
    await tester.pumpAndSettle();

    expect(find.text('You have 1 favorites:'), findsOneWidget);
  });
}
