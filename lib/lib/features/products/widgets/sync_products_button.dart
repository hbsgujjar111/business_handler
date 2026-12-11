import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../../utils/constants/colors.dart';
import '../../../../utils/helpers/safe_action.dart';
import '../models/product_sync_result.dart';
import '../providers/product_sync_provider.dart';

class SyncProductsButton extends ConsumerWidget {
  final String businessId;

  const SyncProductsButton({super.key, required this.businessId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syncing = ref.watch(isSyncingProductsProvider);
    return TextButton.icon(
      style: TextButton.styleFrom(foregroundColor: KColors.primary),
      icon: syncing
          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.sync, size: 18),
      label: Text(syncing ? 'Syncing...' : 'Sync Products'),
      onPressed: syncing
          ? null
          : () async {
              ProductSyncResult? result;
              await runSafely(
                () async => result = await ref.read(productSyncActionsProvider).syncNow(businessId),
                failureMessage: 'Could not sync products.',
              );
              final r = result;
              if (r == null || !context.mounted) return;
              await showDialog<void>(
                context: context,
                builder: (_) => AlertDialog(
                  title: Text(r.summary),
                  content: r.notes.isEmpty
                      ? const Text('Catalog matches your Google Sheet.')
                      : SizedBox(width: 360, child: SingleChildScrollView(child: Text(r.notes.join('\n')))),
                  actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
                ),
              );
            },
    );
  }
}

/// "Last sync: 3h ago (auto)" line.
class LastSyncLine extends ConsumerWidget {
  final String businessId;

  const LastSyncLine({super.key, required this.businessId});

  static String ago(DateTime t, DateTime now) {
    final d = now.difference(t);
    if (d.inMinutes < 1) return 'just now';
    if (d.inMinutes < 60) return '${d.inMinutes}m ago';
    if (d.inHours < 48) return '${d.inHours}h ago';
    return '${d.inDays}d ago';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final last = ref.watch(lastProductSyncProvider(businessId)).value;
    if (last == null || last.ranAt == null) {
      return const Text(
        'Edit toys in your Google Sheet, then tap Sync Products.',
        style: TextStyle(fontSize: 12, color: KColors.textMuted),
      );
    }
    final status = last.ok ? last.summary : 'failed';
    return Text(
      'Last sync: ${ago(last.ranAt!, DateTime.now())} (${last.source}) - $status',
      style: TextStyle(fontSize: 12, color: last.ok ? KColors.textMuted : KColors.expense),
    );
  }
}
