import 'package:flutter/material.dart';

import '../../../utils/constants/colors.dart';
import '../../../utils/extensions/context_extensions.dart';
import '../../../utils/helpers/money_input.dart';
import '../../products/models/product_model.dart';
import '../../products/widgets/product_detail_dialog.dart';

class DashboardProductRow extends StatelessWidget {
  final Product product;

  const DashboardProductRow({super.key, required this.product});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => showDialog<void>(context: context, builder: (_) => ProductDetailDialog(product: product)),
      child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        spacing: 10,
        children: [
          // Product Thumbnail
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: KColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(8),
              image: product.imageUrl.isNotEmpty
                  ? DecorationImage(image: NetworkImage(product.imageUrl), fit: BoxFit.cover)
                  : null,
            ),
            child: product.imageUrl.isEmpty
                ? const Icon(Icons.toys_outlined, size: 20, color: KColors.textMuted)
                : null,
          ),

          // Product Details (Auto-wraps on small screens)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      "Cost: ${product.costPrice.toStringAsFixed(0)}${product.otherCost > 0 ? ' + ${product.otherCost.toStringAsFixed(0)}' : ''}",
                      style: context.textTheme.bodySmall?.copyWith(color: KColors.textMuted),
                    ),
                    Text(
                      "Sell: PKR ${product.sellingPrice.toStringAsFixed(0)}",
                      style: context.textTheme.bodySmall?.copyWith(color: KColors.cash, fontWeight: FontWeight.w500),
                    ),
                    Text(
                      "Profit: ${MoneyInput.format(product.sellingPrice - product.costPrice - product.otherCost)}",
                      style: context.textTheme.bodySmall?.copyWith(color: KColors.profit, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }
}
