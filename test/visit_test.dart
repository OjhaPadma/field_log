import 'package:field_log/models/visit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('new visits have unique IDs and round-trip as pending', () {
    Visit create() =>
        Visit(shopName: ' Shop ', outcome: Outcome.noOrder, note: ' ');
    final visit = create();
    expect(visit.id, isNot(create().id));
    final restored = Visit.fromRow(visit.toRow());
    expect(restored.toRow(), visit.toRow());
    expect(restored.shopName, 'Shop');
    expect(restored.note, isNull);
    expect(restored.syncStatus, SyncStatus.pending);
    expect(restored.attempts, 0);
  });

  test('blank shop names are rejected', () {
    expect(
      () => Visit(shopName: ' ', outcome: Outcome.noOrder),
      throwsArgumentError,
    );
  });
}
