import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../data/services/image_services.dart';
import '../../../utils/constants/colors.dart';
import '../../../utils/extensions/context_extensions.dart';
import '../../../utils/helpers/money_input.dart';
import '../../../utils/helpers/safe_action.dart';
import '../../../utils/helpers/snackbar_helper.dart';
import '../models/product_model.dart';
import '../providers/product_provider.dart';

class ProductFormDialog extends ConsumerWidget {
  final String businessId;
  final Product? productToEdit;

  const ProductFormDialog({super.key, required this.businessId, this.productToEdit});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nameCtrl = ref.watch(productNameCtrlProvider);
    final skuCtrl = ref.watch(productSkuCtrlProvider);
    final costCtrl = ref.watch(productCostCtrlProvider);
    final sellCtrl = ref.watch(productSellCtrlProvider);
    final imageUrl = ref.watch(productFormImageProvider);
    final isUploading = ref.watch(isProductUploadingProvider);
    final isSaving = ref.watch(isProductSavingProvider);

    if (productToEdit != null && nameCtrl.text.isEmpty) {
      nameCtrl.text = productToEdit!.name;
      skuCtrl.text = productToEdit!.sku;
      costCtrl.text = MoneyInput.format(productToEdit!.costPrice);
      sellCtrl.text = MoneyInput.format(productToEdit!.sellingPrice);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (productToEdit!.imageUrl.isNotEmpty && imageUrl == null) {
          ref.read(productFormImageProvider.notifier).state = productToEdit!.imageUrl;
        }
      });
    }

    return Dialog(
      backgroundColor: KColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [
                Text(
                  productToEdit == null ? "Add New Toy" : "Edit Toy",
                  style: context.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                Center(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 110,
                        height: 110,
                        decoration: BoxDecoration(
                          color: KColors.surfaceSubtle,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: KColors.border),
                          image: imageUrl != null && imageUrl.isNotEmpty
                              ? DecorationImage(image: NetworkImage(imageUrl), fit: BoxFit.cover)
                              : null,
                        ),
                        child: (imageUrl == null || imageUrl.isEmpty) && !isUploading
                            ? const Icon(Icons.add_a_photo_outlined, size: 36, color: KColors.textMuted)
                            : null,
                      ),
                      if (isUploading) const CircularProgressIndicator(),
                      Positioned.fill(
                        child: Material(
                          color: KColors.kTransparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: (isUploading || isSaving)
                                ? null
                                : () async {
                                    ref.read(isProductUploadingProvider.notifier).state = true;
                                    try {
                                      final uploaded = await ImageUploadService.pickCompressAndUpload(businessId);
                                      if (uploaded != null && context.mounted) {
                                        ref.read(productFormImageProvider.notifier).state = uploaded;
                                      }
                                    } on FormatException catch (e) {
                                      SnackbarHelper.warningSnackBar(e.message);
                                    } catch (e) {
                                      debugPrint('Image upload failed: $e');
                                      SnackbarHelper.errorSnackBar('Image upload failed. Please try again.');
                                    } finally {
                                      if (context.mounted) {
                                        ref.read(isProductUploadingProvider.notifier).state = false;
                                      }
                                    }
                                  },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  "Tap box to upload & compress photo",
                  textAlign: TextAlign.center,
                  style: context.textTheme.bodySmall?.copyWith(color: KColors.textMuted),
                ),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: "Toy Name",
                    filled: true,
                    fillColor: KColors.surfaceSubtle,
                  ),
                ),
                TextField(
                  controller: skuCtrl,
                  decoration: const InputDecoration(
                    labelText: "SKU / Code (optional)",
                    filled: true,
                    fillColor: KColors.surfaceSubtle,
                  ),
                ),
                Row(
                  spacing: 10,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: costCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                        decoration: const InputDecoration(
                          labelText: "Cost Price (PKR)",
                          filled: true,
                          fillColor: KColors.surfaceSubtle,
                        ),
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: sellCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                        decoration: const InputDecoration(
                          labelText: "Sale Price (PKR)",
                          filled: true,
                          fillColor: KColors.surfaceSubtle,
                        ),
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  spacing: 10,
                  children: [
                    TextButton(onPressed: isSaving ? null : () => Navigator.pop(context), child: const Text("Cancel")),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: KColors.primary,
                        foregroundColor: KColors.kWhite,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      ),
                      onPressed: (isSaving || isUploading)
                          ? null
                          : () async {
                              ref.read(isProductSavingProvider.notifier).state = true;
                              final ok = await runSafely(
                                () => ref
                                    .read(productActionsProvider)
                                    .saveProduct(businessId: businessId, editProductId: productToEdit?.id),
                                successMessage: productToEdit == null ? 'Toy added' : 'Toy updated',
                                failureMessage: 'Could not save the toy.',
                              );
                              if (!context.mounted) return;
                              if (ok) {
                                Navigator.pop(context);
                              } else {
                                ref.read(isProductSavingProvider.notifier).state = false;
                              }
                            },
                      child: isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: KColors.kWhite),
                            )
                          : const Text("Save Toy"),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
