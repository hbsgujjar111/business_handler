import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/order_status.dart';

/// Open (pending) orders: how many and their total sale amount.
final pendingOrdersProvider = FutureProvider.autoDispose.family<({int count, double total}), String>((
  ref,
  businessId,
) async {
  try {
    final res = await Supabase.instance.client
        .from('sales')
        .select('selling_price')
        .eq('business_id', businessId)
        .eq('order_status', OrderStatus.pending);
    final rows = res as List;
    final total = rows.fold<double>(0, (sum, r) => sum + ((r['selling_price'] as num?)?.toDouble() ?? 0));
    return (count: rows.length, total: total);
  } catch (_) {
    return (count: 0, total: 0.0); // SQL pack not applied yet: just hide the line
  }
});
