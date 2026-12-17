import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../utils/constants/colors.dart';
import '../../../utils/extensions/context_extensions.dart';
import '../../../utils/helpers/safe_action.dart';
import '../../products/models/product_model.dart';
import '../../products/providers/product_provider.dart';
import '../models/order_status.dart';
import '../providers/sale_form_provider.dart';

class RecordSaleSheet extends ConsumerWidget {
  final String businessId;

  const RecordSaleSheet({super.key, required this.businessId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(productsListProvider(businessId));
    final selectedProduct = ref.watch(selectedProductProvider);
    final qtyCtrl = ref.watch(saleQtyControllerProvider);
    final sellCtrl = ref.watch(salePriceControllerProvider);
    final costCtrl = ref.watch(saleCostControllerProvider);
    final otherCtrl = ref.watch(saleOtherCostControllerProvider);
    final nameCtrl = ref.watch(saleCustomerNameControllerProvider);
    final phoneCtrl = ref.watch(saleCustomerPhoneControllerProvider);
    final status = ref.watch(saleStatusProvider);
    final isSaving = ref.watch(isSavingSaleProvider);
    final actions = ref.read(saleActionsProvider);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: KColors.surface,
          borderRadius: context.isMobile
              ? const BorderRadius.vertical(top: Radius.circular(20))
              : BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text("Record Customer Sale", style: context.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            productsAsync.when(
              data: (products) => DropdownButtonFormField<Product>(
                initialValue: selectedProduct,
                hint: const Text("Select Product from Catalog"),
                isExpanded: true,
                items: products.map((p) {
                  return DropdownMenuItem<Product>(
                    value: p,
                    child: Row(
                      spacing: 10,
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            image: p.imageUrl.isNotEmpty
                                ? DecorationImage(image: NetworkImage(p.imageUrl), fit: BoxFit.cover)
                                : null,
                            color: KColors.surfaceSubtle,
                          ),
                          child: p.imageUrl.isEmpty
                              ? const Icon(Icons.image, size: 16, color: KColors.textMuted)
                              : null,
                        ),
                        Expanded(child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: actions.onSelectProduct,
              ),
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => const Text("Failed to load catalog"),
            ),
            if (selectedProduct != null && selectedProduct.imageUrl.isNotEmpty)
              Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(selectedProduct.imageUrl, height: 80, width: 80, fit: BoxFit.cover),
                ),
              ),
            TextField(
              controller: qtyCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: "Quantity", filled: true, fillColor: KColors.surfaceSubtle),
              onChanged: actions.recalculateByQuantity,
            ),
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: TextField(
                    controller: sellCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                    decoration: const InputDecoration(
                      labelText: "Total Sale (PKR)",
                      filled: true,
                      fillColor: KColors.surfaceSubtle,
                    ),
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: costCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                    decoration: const InputDecoration(
                      labelText: "Toy Cost - wholesale (PKR)",
                      filled: true,
                      fillColor: KColors.surfaceSubtle,
                    ),
                  ),
                ),
              ],
            ),
            TextField(
              controller: otherCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              decoration: const InputDecoration(
                labelText: "Other costs - delivery, buffer (PKR)",
                filled: true,
                fillColor: KColors.surfaceSubtle,
              ),
            ),
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: TextField(
                    controller: nameCtrl,
                    maxLength: 80,
                    decoration: const InputDecoration(
                      labelText: "Customer (optional)",
                      counterText: '',
                      filled: true,
                      fillColor: KColors.surfaceSubtle,
                    ),
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    maxLength: 25,
                    decoration: const InputDecoration(
                      labelText: "Phone (optional)",
                      counterText: '',
                      filled: true,
                      fillColor: KColors.surfaceSubtle,
                    ),
                  ),
                ),
              ],
            ),
            DropdownButtonFormField<String>(
              initialValue: status,
              decoration: const InputDecoration(labelText: "Order status", filled: true, fillColor: KColors.surfaceSubtle),
              items: [
                for (final s in OrderStatus.all) DropdownMenuItem(value: s, child: Text(OrderStatus.label(s))),
              ],
              onChanged: (v) => ref.read(saleStatusProvider.notifier).state = v ?? OrderStatus.delivered,
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: KColors.profit,
                foregroundColor: KColors.kWhite,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: isSaving
                  ? null
                  : () async {
                      ref.read(isSavingSaleProvider.notifier).state = true;
                      final ok = await runSafely(
                        () => actions.submitSale(businessId),
                        successMessage: 'Sale saved',
                        failureMessage: 'Could not save the sale.',
                      );
                      if (!context.mounted) return;
                      if (ok) {
                        Navigator.pop(context);
                      } else {
                        ref.read(isSavingSaleProvider.notifier).state = false;
                      }
                    },
              child: isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: KColors.kWhite),
                    )
                  : const Text("Confirm Sale"),
            ),
          ],
        ),
      ),
    );
  }
}
