import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../utils/constants/colors.dart';
import '../../../utils/extensions/context_extensions.dart';
import '../../../utils/helpers/confirm_dialog.dart';
import '../../../utils/helpers/money_input.dart';
import '../../../utils/helpers/safe_action.dart';
import '../../dashboard/providers/dashboard_provider.dart';
import '../models/partner_balance.dart';
import '../providers/partner_balances_provider.dart';

/// Pay back partners one at a time.
class ReimbursePartnersSheet extends ConsumerStatefulWidget {
  final String businessId;

  const ReimbursePartnersSheet({super.key, required this.businessId});

  @override
  ConsumerState<ReimbursePartnersSheet> createState() => _ReimbursePartnersSheetState();
}

class _ReimbursePartnersSheetState extends ConsumerState<ReimbursePartnersSheet> {
  String? _busyKey;

  @override
  Widget build(BuildContext context) {
    final balances = ref.watch(partnerBalancesProvider(widget.businessId));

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
        child: balances.when(
          loading: () => const SizedBox(height: 120, child: Center(child: CircularProgressIndicator())),
          error: (e, st) => Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              const Text('Could not load partner balances.'),
              ElevatedButton(
                onPressed: () => ref.invalidate(partnerBalancesProvider(widget.businessId)),
                child: const Text('Retry'),
              ),
            ],
          ),
          data: (list) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Text('Reimburse Partners', style: context.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                if (list.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text('No partner is owed anything.'),
                  )
                else ...[
                  Text(
                    'Tap Pay when you have paid that partner back. Each partner is settled separately.',
                    style: context.textTheme.bodySmall?.copyWith(color: KColors.textSecondary),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 360),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: list.length,
                      separatorBuilder: (context, index) => const Divider(height: 1, color: KColors.surfaceSubtle),
                      itemBuilder: (context, index) => _row(context, list[index]),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _row(BuildContext context, PartnerBalance b) {
    final busy = _busyKey == b.key;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        spacing: 10,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(b.name, style: context.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold)),
                Text(
                  '${b.pendingCount} expense${b.pendingCount == 1 ? '' : 's'}  •  ${MoneyInput.pkr(b.owed)}',
                  style: context.textTheme.bodySmall?.copyWith(color: KColors.textSecondary),
                ),
              ],
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: KColors.reimbursement, foregroundColor: KColors.kWhite),
            onPressed: _busyKey != null ? null : () => _pay(b),
            child: busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: KColors.kWhite),
                  )
                : const Text('Pay'),
          ),
        ],
      ),
    );
  }

  Future<void> _pay(PartnerBalance b) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Reimburse ${b.name}',
      message: 'Mark ${MoneyInput.pkr(b.owed)} owed to ${b.name} as paid back? This reduces Wallet Cash.',
      confirmLabel: 'Mark as paid',
    );
    if (!confirmed || !mounted) return;

    setState(() => _busyKey = b.key);
    await runSafely(
      () => ref.read(dashboardFinancialsProvider.notifier).reimbursePartner(memberId: b.memberId, name: b.name),
      successMessage: '${b.name} reimbursed',
      failureMessage: 'Could not update reimbursements.',
    );
    if (!mounted) return;
    ref.invalidate(partnerBalancesProvider(widget.businessId));
    setState(() => _busyKey = null);
  }
}
