import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../utils/constants/colors.dart';
import '../../../utils/extensions/context_extensions.dart';
import '../../../utils/helpers/money_input.dart';
import '../../../utils/helpers/snackbar_helper.dart';
import '../providers/best_sellers_provider.dart';
import '../providers/dashboard_provider.dart';
import '../providers/profit_split_provider.dart';
import '../utils/report_builder.dart';

/// Top 5 toys by profit for the selected period + a button that copies the full report as CSV text.
class BestSellersCard extends ConsumerWidget {
  final String businessId;
  final String businessName;
  final String periodLabel;
  const BestSellersCard({
    super.key,
    required this.businessId,
    required this.businessName,
    required this.periodLabel,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(bestSellersProvider(businessId)).value ?? const [];
    if (all.isEmpty) return const SizedBox.shrink();
    final top = all.take(5).toList();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: KColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: KColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Best sellers - $periodLabel',
                  style: context.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: KColors.primary, visualDensity: VisualDensity.compact),
                icon: const Icon(Icons.copy_all_outlined, size: 16),
                label: const Text('Copy report'),
                onPressed: () async {
                  final s = ref.read(dashboardFinancialsProvider);
                  final csv = buildReportCsv(
                    businessName: businessName,
                    periodLabel: periodLabel,
                    generatedOn: DateFormat('d MMM yyyy').format(DateTime.now()),
                    sales: s.periodSales,
                    toyCost: s.periodToyCost,
                    otherCosts: s.periodOtherCost,
                    expenses: s.periodExpenses,
                    profit: s.periodProfit,
                    shares: ref.read(profitSplitProvider(businessId)).value ?? const [],
                    products: all,
                  );
                  await Clipboard.setData(ClipboardData(text: csv));
                  SnackbarHelper.successSnackBar('Report copied. Paste it into Sheets, Excel or a message.');
                },
              ),
            ],
          ),
          for (var i = 0; i < top.length; i++)
            Row(
              spacing: 8,
              children: [
                SizedBox(width: 18, child: Text('${i + 1}.', style: const TextStyle(color: KColors.textMuted))),
                Expanded(child: Text('${top[i].toyName}  ×${top[i].units}', maxLines: 1, overflow: TextOverflow.ellipsis)),
                Text(
                  MoneyInput.pkr(top[i].profit),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: top[i].profit < 0 ? KColors.expense : KColors.profit,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
