/// Result of one product sync (from the Edge Function or a row of product_sync_runs).
class ProductSyncResult {
  final DateTime? ranAt;
  final String source;
  final bool ok;
  final int inserted;
  final int updated;
  final int deleted;
  final int skipped;
  final List<String> notes;
  final int imagesPending;

  const ProductSyncResult({
    this.ranAt,
    this.source = 'manual',
    this.ok = true,
    this.inserted = 0,
    this.updated = 0,
    this.deleted = 0,
    this.skipped = 0,
    this.notes = const [],
    this.imagesPending = 0,
  });

  factory ProductSyncResult.fromMap(Map<String, dynamic> m) {
    int n(Object? v) => (v as num?)?.toInt() ?? 0;
    final rawNotes = m['notes'];
    final msg = m['message'] as String?;
    return ProductSyncResult(
      ranAt: m['ran_at'] == null ? null : DateTime.tryParse(m['ran_at'].toString())?.toLocal(),
      source: (m['source'] as String?) ?? 'manual',
      ok: (m['ok'] as bool?) ?? true,
      inserted: n(m['inserted']),
      updated: n(m['updated']),
      deleted: n(m['deleted']),
      skipped: n(m['skipped']),
      imagesPending: (m['images_pending'] as num?)?.toInt() ?? 0,
      notes: rawNotes is List
          ? rawNotes.map((e) => e.toString()).toList()
          : (msg == null || msg.isEmpty ? const [] : msg.split('\n')),
    );
  }

  /// Adds a follow-up run (same sync repeated for waiting pictures) to this one.
  ProductSyncResult merge(ProductSyncResult next) => ProductSyncResult(
    ranAt: next.ranAt ?? ranAt,
    source: source,
    ok: ok && next.ok,
    inserted: inserted + next.inserted,
    updated: updated + next.updated,
    deleted: deleted + next.deleted,
    skipped: skipped > next.skipped ? skipped : next.skipped,
    notes: {...notes.where((n) => !n.contains('still waiting')), ...next.notes}.toList(),
    imagesPending: next.imagesPending,
  );

  bool get hasChanges => inserted + updated + deleted > 0;

  String get summary {
    if (!ok) return 'Sync failed';
    if (!hasChanges && skipped == 0) return 'Already up to date';
    final parts = <String>[
      if (inserted > 0) '$inserted added',
      if (updated > 0) '$updated updated',
      if (deleted > 0) '$deleted removed',
      if (skipped > 0) '$skipped skipped',
    ];
    return parts.join(', ');
  }
}
