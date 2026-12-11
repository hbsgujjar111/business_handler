import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/sale_record.dart';

/// Sales whose toy cost has not been paid to the wholesaler yet (oldest first).
/// Treats a NULL flag as unpaid, the same way the dashboard totals do.
final unpaidSalesProvider = FutureProvider.autoDispose.family<List<SaleRecord>, String>((ref, businessId) async {
  final res = await Supabase.instance.client
      .from('sales')
      .select()
      .eq('business_id', businessId)
      .or('is_toy_cost_paid.is.false,is_toy_cost_paid.is.null')
      .order('created_at', ascending: true);
  return (res as List).map((e) => SaleRecord.fromMap(e as Map<String, dynamic>)).toList();
});
