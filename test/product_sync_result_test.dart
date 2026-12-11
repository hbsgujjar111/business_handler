import 'package:business_handler/lib/features/products/models/product_sync_result.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('summary lists only non-zero parts', () {
    final r = ProductSyncResult.fromMap({'inserted': 2, 'updated': 0, 'deleted': 1, 'skipped': 3});
    expect(r.summary, '2 added, 1 removed, 3 skipped');
  });

  test('nothing to do', () {
    expect(const ProductSyncResult().summary, 'Already up to date');
  });

  test('failed run', () {
    expect(ProductSyncResult.fromMap({'ok': false, 'message': 'boom'}).summary, 'Sync failed');
  });

  test('notes come from list or from stored message', () {
    expect(ProductSyncResult.fromMap({'notes': ['a', 'b']}).notes, ['a', 'b']);
    expect(ProductSyncResult.fromMap({'message': 'x\ny'}).notes, ['x', 'y']);
  });

  test('parses ran_at', () {
    expect(ProductSyncResult.fromMap({'ran_at': '2026-12-09T06:00:00Z'}).ranAt, isNotNull);
  });
}
