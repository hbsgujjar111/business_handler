import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/legacy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/product_sync_result.dart';
import 'product_provider.dart';

final isSyncingProductsProvider = StateProvider<bool>((ref) => false);

/// Most recent sync run (null if none yet, or if fix_pack_5.sql has not been run).
final lastProductSyncProvider = FutureProvider.autoDispose.family<ProductSyncResult?, String>((ref, businessId) async {
  try {
    final res = await Supabase.instance.client
        .from('product_sync_runs')
        .select()
        .eq('business_id', businessId)
        .order('ran_at', ascending: false)
        .limit(1);
    final rows = res as List;
    return rows.isEmpty ? null : ProductSyncResult.fromMap(Map<String, dynamic>.from(rows.first as Map));
  } catch (_) {
    return null;
  }
});

final productSyncActionsProvider = Provider((ref) => ProductSyncActions(ref));

class ProductSyncActions {
  final Ref _ref;

  ProductSyncActions(this._ref);

  Future<ProductSyncResult> syncNow(String businessId) async {
    _ref.read(isSyncingProductsProvider.notifier).state = true;
    try {
      final res = await Supabase.instance.client.functions.invoke('sync-products', body: {'business_id': businessId});
      final data = res.data;
      if (data is! Map) throw const FormatException('Unexpected reply from the sync service.');
      return ProductSyncResult.fromMap(Map<String, dynamic>.from(data));
    } on FunctionException catch (e) {
      final d = e.details;
      final msg = d is Map && d['error'] != null ? d['error'].toString() : 'Sync service error (${e.status}).';
      throw FormatException(msg);
    } finally {
      _ref.read(isSyncingProductsProvider.notifier).state = false;
      _ref.invalidate(productsListProvider(businessId));
      _ref.invalidate(lastProductSyncProvider(businessId));
    }
  }
}
