import 'package:field_log/models/visit.dart';
import 'package:field_log/ui/log_visit_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('validates fields and preserves input after a failed write', (
    tester,
  ) async {
    final attempts = <Visit>[];
    await tester.pumpWidget(
      MaterialApp(
        home: LogVisitScreen(
          onSave: (visit) async {
            attempts.add(visit);
            throw Exception('Write failed');
          },
        ),
      ),
    );
    final shop = find.byType(TextFormField).first;
    await tester.enterText(shop, '   ');
    await tester.tap(find.text('Save visit'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a shop name'), findsOneWidget);
    expect(find.text('Choose an outcome'), findsOneWidget);
    expect(attempts, isEmpty);
    await tester.enterText(shop, 'Market');
    await tester.tap(find.byType(DropdownButtonFormField<Outcome>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('No order').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save visit'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not save'), findsOneWidget);
    expect(find.text('Market'), findsOneWidget);
    await tester.tap(find.text('Save visit'));
    await tester.pumpAndSettle();
    expect(attempts.length, 2);
    expect(attempts.last.outcome, Outcome.noOrder);
  });
}
