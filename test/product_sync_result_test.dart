import 'package:flutter_test/flutter_test.dart';
import 'package:business_handler/features/products/models/product_sync_result.dart';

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

  test('merge adds counts, keeps notes once, takes the latest pending count', () {
    final a = ProductSyncResult.fromMap({
      'inserted': 20, 'skipped': 1, 'images_pending': 10,
      'notes': ['Row 5 skipped: x', '10 picture(s) are still waiting and will load on the next sync.'],
    });
    final b = ProductSyncResult.fromMap({'updated': 10, 'images_pending': 0, 'notes': ['Image for TOY-0030: too big']});
    final m = a.merge(b);
    expect(m.inserted, 20);
    expect(m.updated, 10);
    expect(m.imagesPending, 0);
    expect(m.notes, ['Row 5 skipped: x', 'Image for TOY-0030: too big']);
  });
}
