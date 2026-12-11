import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../../utils/constants/colors.dart';
import '../../../../utils/extensions/context_extensions.dart';
import '../../../../utils/helpers/money_input.dart';
import '../providers/profit_split_provider.dart';

class ProfitSplitCard extends ConsumerWidget {
  final String businessId;
  final String periodLabel;

  const ProfitSplitCard({super.key, required this.businessId, required this.periodLabel});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shares = ref.watch(profitSplitProvider(businessId)).value ?? const [];
    if (shares.length < 2) return const SizedBox.shrink();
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
          Text(
            'Profit split - $periodLabel',
            style: context.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          for (final s in shares)
            Row(
              children: [
                Expanded(child: Text('${s.name} (${s.percent.toStringAsFixed(s.percent % 1 == 0 ? 0 : 1)}%)')),
                Text(
                  MoneyInput.pkr(s.amount),
                  style: TextStyle(fontWeight: FontWeight.w600, color: s.amount < 0 ? KColors.expense : KColors.profit),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
