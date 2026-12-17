import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/legacy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../utils/helpers/money_input.dart';
import '../../dashboard/providers/dashboard_provider.dart';
import '../../products/models/product_model.dart';
import '../models/order_status.dart';
import '../providers/pending_orders_provider.dart';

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

final saleCustomerNameControllerProvider = Provider.autoDispose<TextEditingController>((ref) {
  final c = TextEditingController();
  ref.onDispose(c.dispose);
  return c;
});

final saleCustomerPhoneControllerProvider = Provider.autoDispose<TextEditingController>((ref) {
  final c = TextEditingController();
  ref.onDispose(c.dispose);
  return c;
});

final saleStatusProvider = StateProvider.autoDispose<String>((ref) => OrderStatus.delivered);

/// Allows digits, spaces, + - ( ) and at most 25 characters. Empty is fine.
String? validatePhone(String v) {
  final t = v.trim();
  if (t.length > 25 || !RegExp(r'^[0-9+\-() ]*$').hasMatch(t)) return null;
  return t;
}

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
    final name = ref.read(saleCustomerNameControllerProvider).text.trim();
    if (name.length > 80) throw const FormatException('Customer name is too long (80 characters max)');
    final phone = validatePhone(ref.read(saleCustomerPhoneControllerProvider).text);
    if (phone == null) throw const FormatException('Phone can only have digits, + - ( ) and spaces (25 max)');

    await Supabase.instance.client.from('sales').insert({
      'business_id': businessId,
      'product_id': product?.id,
      'toy_name': product?.name ?? 'Manual Sale',
      'quantity': qty,
      'selling_price': sell,
      'toy_cost': cost,
      'other_cost': other,
      'customer_name': name,
      'customer_phone': phone,
      'order_status': ref.read(saleStatusProvider),
    });

    ref.invalidate(pendingOrdersProvider(businessId));
    await ref.read(dashboardFinancialsProvider.notifier).refresh();
  }
}
