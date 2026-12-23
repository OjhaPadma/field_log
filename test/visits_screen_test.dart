import 'package:field_log/data/visit_repository.dart';
import 'package:field_log/models/visit.dart';
import 'package:field_log/ui/visits_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _LocalVisits extends ChangeNotifier implements VisitRepository {
  final rows = <Visit>[];

  @override
  Future<List<Visit>> today() async => List.of(rows);

  @override
  Future<void> save(Visit visit) async {
    rows.add(visit);
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('offline save refreshes the empty list without another tap', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (_) async => ['none'],
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
      (_) async => null,
    );
    final repository = _LocalVisits();
    await tester.pumpWidget(MaterialApp(home: VisitsScreen(repository)));
    await tester.pumpAndSettle();
    expect(find.text('No visits today'), findsOneWidget);

    await repository.save(Visit(shopName: 'Market', outcome: Outcome.noOrder));
    await tester.pumpAndSettle();
    expect(find.text('Market'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('0 of 1 synced'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
