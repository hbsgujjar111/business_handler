import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../features/products/models/product_model.dart';

/// Read-only: products are edited in the Google Sheet and synced by the sync-products function.
final productsListProvider = FutureProvider.family<List<Product>, String>((ref, businessId) async {
  final res = await Supabase.instance.client
      .from('products')
      .select()
      .eq('business_id', businessId)
      .order('created_at', ascending: true);
  return (res as List).map((e) => Product.fromMap(e)).toList();
});
