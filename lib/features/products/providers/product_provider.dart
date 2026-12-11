import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/legacy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../utils/helpers/money_input.dart';
import '../models/product_model.dart';

final productsListProvider = FutureProvider.family<List<Product>, String>((ref, businessId) async {
  final res = await Supabase.instance.client
      .from('products')
      .select()
      .eq('business_id', businessId)
      .order('created_at', ascending: true);
  return (res as List).map((e) => Product.fromMap(e)).toList();
});

final productFormImageProvider = StateProvider.autoDispose<String?>((ref) => null);
final isProductUploadingProvider = StateProvider.autoDispose<bool>((ref) => false);

/// True while a product is being saved (disables the Save button).
final isProductSavingProvider = StateProvider.autoDispose<bool>((ref) => false);

final productNameCtrlProvider = Provider.autoDispose<TextEditingController>((ref) {
  final c = TextEditingController();
  ref.onDispose(c.dispose);
  return c;
});

final productSkuCtrlProvider = Provider.autoDispose<TextEditingController>((ref) {
  final c = TextEditingController();
  ref.onDispose(c.dispose);
  return c;
});

final productCostCtrlProvider = Provider.autoDispose<TextEditingController>((ref) {
  final c = TextEditingController();
  ref.onDispose(c.dispose);
  return c;
});

final productSellCtrlProvider = Provider.autoDispose<TextEditingController>((ref) {
  final c = TextEditingController();
  ref.onDispose(c.dispose);
  return c;
});

final productActionsProvider = Provider((ref) => ProductActions(ref));

class ProductActions {
  final Ref ref;

  ProductActions(this.ref);

  void prepareForEdit(Product product) {
    ref.read(productNameCtrlProvider).text = product.name;
    ref.read(productSkuCtrlProvider).text = product.sku;
    ref.read(productCostCtrlProvider).text = MoneyInput.format(product.costPrice);
    ref.read(productSellCtrlProvider).text = MoneyInput.format(product.sellingPrice);
    ref.read(productFormImageProvider.notifier).state = product.imageUrl.isEmpty ? null : product.imageUrl;
  }

  /// Throws [FormatException] for invalid input; any other error comes from Supabase.
  /// Call through runSafely().
  Future<void> saveProduct({required String businessId, String? editProductId}) async {
    final name = ref.read(productNameCtrlProvider).text.trim();
    final cost = MoneyInput.parseAmount(ref.read(productCostCtrlProvider).text);
    final sell = MoneyInput.parseAmount(ref.read(productSellCtrlProvider).text);

    if (name.isEmpty) throw const FormatException('Enter the toy name');
    if (cost == null || cost < 0) throw const FormatException('Enter a valid cost price');
    if (sell == null || sell <= 0) throw const FormatException('Enter a valid sale price (greater than 0)');

    final fields = {
      'name': name,
      'sku': ref.read(productSkuCtrlProvider).text.trim(),
      'cost_price': cost,
      'selling_price': sell,
      'image_url': ref.read(productFormImageProvider) ?? '',
    };

    if (editProductId == null) {
      await Supabase.instance.client.from('products').insert({'business_id': businessId, ...fields});
    } else {
      // business_id is not sent on update, so a product cannot be moved to another business.
      await Supabase.instance.client
          .from('products')
          .update(fields)
          .eq('id', editProductId)
          .eq('business_id', businessId);
    }

    ref.invalidate(productsListProvider(businessId));
  }

  /// Call through runSafely().
  Future<void> deleteProduct({required String businessId, required String productId}) async {
    await Supabase.instance.client.from('products').delete().eq('id', productId).eq('business_id', businessId);
    ref.invalidate(productsListProvider(businessId));
  }
}
