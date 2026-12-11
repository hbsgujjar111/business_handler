import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/legacy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../utils/helpers/money_input.dart';
import '../../dashboard/providers/dashboard_provider.dart';
import '../../products/models/product_model.dart';

final selectedProductProvider = StateProvider.autoDispose<Product?>((ref) => null);

/// True while a sale is being saved (disables the Confirm button).
final isSavingSaleProvider = StateProvider.autoDispose<bool>((ref) => false);

final saleQtyControllerProvider = Provider.autoDispose<TextEditingController>((ref) {
  final c = TextEditingController(text: "1");
  ref.onDispose(c.dispose);
  return c;
});

final salePriceControllerProvider = Provider.autoDispose<TextEditingController>((ref) {
  final c = TextEditingController();
  ref.onDispose(c.dispose);
  return c;
});

final saleCostControllerProvider = Provider.autoDispose<TextEditingController>((ref) {
  final c = TextEditingController();
  ref.onDispose(c.dispose);
  return c;
});

final saleOtherCostControllerProvider = Provider.autoDispose<TextEditingController>((ref) {
  final c = TextEditingController();
  ref.onDispose(c.dispose);
  return c;
});

final saleActionsProvider = Provider((ref) => SaleActions(ref));

class SaleActions {
  final Ref ref;

  SaleActions(this.ref);

  void onSelectProduct(Product? product) {
    ref.read(selectedProductProvider.notifier).state = product;
    if (product != null) {
      final qty = int.tryParse(ref.read(saleQtyControllerProvider).text.trim()) ?? 1;
      ref.read(salePriceControllerProvider).text = MoneyInput.format(product.sellingPrice * qty);
      ref.read(saleCostControllerProvider).text = MoneyInput.format(product.costPrice * qty);
      ref.read(saleOtherCostControllerProvider).text = MoneyInput.format(product.otherCost * qty);
    }
  }

  void recalculateByQuantity(String qtyText) {
    final product = ref.read(selectedProductProvider);
    if (product != null) {
      final qty = int.tryParse(qtyText.trim()) ?? 1;
      ref.read(salePriceControllerProvider).text = MoneyInput.format(product.sellingPrice * qty);
      ref.read(saleCostControllerProvider).text = MoneyInput.format(product.costPrice * qty);
      ref.read(saleOtherCostControllerProvider).text = MoneyInput.format(product.otherCost * qty);
    }
  }

  /// Throws [FormatException] for invalid input; any other error comes from Supabase.
  /// Call through runSafely().
  Future<void> submitSale(String businessId) async {
    final product = ref.read(selectedProductProvider);
    final qty = int.tryParse(ref.read(saleQtyControllerProvider).text.trim());
    final sell = MoneyInput.parseAmount(ref.read(salePriceControllerProvider).text);
    final cost = MoneyInput.parseAmount(ref.read(saleCostControllerProvider).text);

    final other = ref.read(saleOtherCostControllerProvider).text.trim().isEmpty
        ? 0.0
        : MoneyInput.parseAmount(ref.read(saleOtherCostControllerProvider).text);

    if (qty == null || qty < 1) throw const FormatException('Quantity must be at least 1');
    if (sell == null || sell <= 0) throw const FormatException('Enter the total sale amount (greater than 0)');
    if (cost == null || cost < 0) throw const FormatException('Enter the toy cost (0 or more)');

    if (other == null || other < 0) throw const FormatException('Other costs must be 0 or more');

    await Supabase.instance.client.from('sales').insert({
      'business_id': businessId,
      'product_id': product?.id,
      'toy_name': product?.name ?? 'Manual Sale',
      'quantity': qty,
      'selling_price': sell,
      'toy_cost': cost,
      'other_cost': other,
    });

    await ref.read(dashboardFinancialsProvider.notifier).refresh();
  }
}
