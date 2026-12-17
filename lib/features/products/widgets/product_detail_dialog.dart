import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../utils/constants/colors.dart';
import '../../../utils/helpers/money_input.dart';
import '../models/product_model.dart';
import '../providers/product_provider.dart';

/// Read-only details of one toy (edit it in the Google Sheet).
class ProductDetailDialog extends ConsumerWidget {
  final Product product;
  const ProductDetailDialog({super.key, required this.product});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = product;
    final totalCost = p.costPrice + p.otherCost;
    final profit = p.sellingPrice - totalCost;
    final margin = p.sellingPrice > 0 ? profit / p.sellingPrice * 100 : 0.0;
    final stats = ref.watch(productStatsProvider(p.id));

    return AlertDialog(
      title: Text(p.name),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              if (p.imageUrl.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    p.imageUrl,
                    height: 220,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox(
                      height: 120,
                      child: Center(child: Icon(Icons.broken_image_outlined, color: KColors.textMuted)),
                    ),
                  ),
                ),
              if (p.sku.isNotEmpty) Text('SKU: ${p.sku}', style: const TextStyle(color: KColors.textMuted)),
              if (p.description.isNotEmpty) Text(p.description),
              const Divider(height: 8),
              _row('Wholesale cost', MoneyInput.pkr(p.costPrice)),
              _row('Other costs (delivery, buffer)', MoneyInput.pkr(p.otherCost)),
              _row('Total cost', MoneyInput.pkr(totalCost)),
              _row('Selling price', MoneyInput.pkr(p.sellingPrice), color: KColors.cash),
              _row(
                'Profit per unit',
                '${MoneyInput.pkr(profit)} (${margin.toStringAsFixed(0)}%)',
                color: profit < 0 ? KColors.expense : KColors.profit,
                bold: true,
              ),
              const Divider(height: 8),
              const Text('Sold so far', style: TextStyle(fontWeight: FontWeight.bold)),
              stats.when(
                data: (s) => Column(
                  spacing: 6,
                  children: [
                    _row('Units', '${s.units}'),
                    _row('Revenue', MoneyInput.pkr(s.revenue)),
                    _row('Profit', MoneyInput.pkr(s.profit), color: s.profit < 0 ? KColors.expense : KColors.profit),
                  ],
                ),
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => const Text('Could not load sales.'),
              ),
              const Text('To change this toy, edit it in your Google Sheet and tap Sync Products.',
                  style: TextStyle(fontSize: 12, color: KColors.textMuted)),
            ],
          ),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
    );
  }

  Widget _row(String label, String value, {Color? color, bool bold = false}) => Row(
    children: [
      Expanded(child: Text(label)),
      Text(value, style: TextStyle(color: color, fontWeight: bold ? FontWeight.bold : FontWeight.w600)),
    ],
  );
}
