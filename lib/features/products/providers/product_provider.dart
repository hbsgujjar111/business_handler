import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/product_model.dart';

/// Read-only: products are edited in the Google Sheet and synced by the sync-products function.
final productsListProvider = FutureProvider.family<List<Product>, String>((ref, businessId) async {
  final res = await Supabase.instance.client
      .from('products')
      .select()
      .eq('business_id', businessId)
      .order('created_at', ascending: true);
  return (res as List).map((e) => Product.fromMap(e)).toList();
});

/// Lifetime sales of one product (returned orders lose their sale amount, like in the dashboard totals).
class ProductStats {
  final int units;
  final double revenue;
  final double profit;
  const ProductStats({this.units = 0, this.revenue = 0, this.profit = 0});

  factory ProductStats.fromRows(List rows) {
    double d(Object? v) => v is num ? v.toDouble() : 0;
    var units = 0;
    var revenue = 0.0;
    var profit = 0.0;
    for (final r in rows) {
      final returned = r['order_status'] == 'returned';
      profit -= d(r['toy_cost']);
      if (returned) continue;
      units += (r['quantity'] as num?)?.toInt() ?? 0;
      revenue += d(r['selling_price']);
      profit += d(r['selling_price']) - d(r['other_cost']);
    }
    return ProductStats(units: units, revenue: revenue, profit: profit);
  }
}

final productStatsProvider = FutureProvider.autoDispose.family<ProductStats, String>((ref, productId) async {
  final res = await Supabase.instance.client
      .from('sales')
      .select('quantity, selling_price, toy_cost, other_cost, order_status')
      .eq('product_id', productId);
  return ProductStats.fromRows(res as List);
});
