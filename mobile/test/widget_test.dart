import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sideeffect_tracker/main.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Add and delete a medicine', (tester) async {
    await tester.pumpWidget(const SideEffectTrackerApp());
    await tester.pumpAndSettle();

    expect(find.text('No medicines yet'), findsOneWidget);

    await tester.tap(find.text('Add medicine'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Aspirin');
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pumpAndSettle();

    expect(find.text('Aspirin'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete').first);
    await tester.pumpAndSettle();
    expect(find.text('No medicines yet'), findsOneWidget);
  });

  testWidgets('Duplicate medicine is rejected', (tester) async {
    await tester.pumpWidget(const SideEffectTrackerApp());
    await tester.pumpAndSettle();

    for (final name in ['Aspirin', 'aspirin']) {
      await tester.tap(find.text('Add medicine'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, name);
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await tester.pumpAndSettle();
    }
    expect(find.text('This medicine is already in your list'), findsOneWidget);
  });

  testWidgets('Write and save a diary note', (tester) async {
    await tester.pumpWidget(const SideEffectTrackerApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Diary'));
    await tester.pumpAndSettle();
    expect(find.text('Past notes (0)'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'I feel dizzy');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Past notes (1)'), findsOneWidget);
    expect(find.text('I feel dizzy'), findsOneWidget);
  });

  testWidgets('Report screen shows alerts and the rules table', (tester) async {
    await tester.pumpWidget(const SideEffectTrackerApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    expect(find.text('Warning sign found: please see a doctor today.'), findsOneWidget);
    expect(find.text('See a doctor now'), findsOneWidget);
    // The common one is further down the list: scroll to it.
    await tester.scrollUntilVisible(find.text('Common side effect'), 200,
        scrollable: find.byType(Scrollable).last);
    expect(find.text('Common side effect'), findsOneWidget);

    await tester.tap(find.byTooltip('Alert rules'));
    await tester.pumpAndSettle();
    expect(find.text('Alert rules'), findsWidgets);
  });
}
