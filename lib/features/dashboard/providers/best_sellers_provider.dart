import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/product_performance.dart';
import 'dashboard_provider.dart';
import 'period_range_provider.dart';

/// Toys ranked by profit for the selected period (up to 50). Empty if fix_pack_14.sql was not run.
final bestSellersProvider = FutureProvider.autoDispose.family<List<ProductPerformance>, String>((
  ref,
  businessId,
) async {
  // Reload when the totals change (new sale, edit, delete).
  ref.watch(dashboardFinancialsProvider.select((s) => s.periodSales + s.periodToyCost + s.periodOtherCost));
  final range = ref.watch(periodRangeProvider);
  try {
    final res = await Supabase.instance.client.rpc('product_performance', params: {
      'p_business_id': businessId,
      'p_from': range.from?.toUtc().toIso8601String(),
      'p_to': range.to?.toUtc().toIso8601String(),
    });
    return (res as List).map((e) => ProductPerformance.fromMap(Map<String, dynamic>.from(e as Map))).toList();
  } catch (_) {
    return const [];
  }
});
