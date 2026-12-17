import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../utils/constants/colors.dart';
import '../../../utils/helpers/money_input.dart';
import '../../sales/providers/pending_orders_provider.dart';

class PendingOrdersLine extends ConsumerWidget {
  final String businessId;
  const PendingOrdersLine({super.key, required this.businessId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(pendingOrdersProvider(businessId)).value;
    if (p == null || p.count == 0) return const SizedBox.shrink();
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => context.push('/history'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: KColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: KColors.border),
        ),
        child: Row(
          spacing: 8,
          children: [
            const Icon(Icons.local_shipping_outlined, size: 18, color: KColors.debt),
            Expanded(
              child: Text(
                '${p.count} pending ${p.count == 1 ? 'order' : 'orders'} - ${MoneyInput.pkr(p.total)} to deliver',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            const Icon(Icons.chevron_right, size: 18, color: KColors.textMuted),
          ],
        ),
      ),
    );
  }
}
