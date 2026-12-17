import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../utils/constants/colors.dart';
import '../../../utils/helpers/confirm_dialog.dart';
import '../../../utils/helpers/money_input.dart';
import '../../../utils/helpers/safe_action.dart';
import '../models/partner_payout.dart';
import '../providers/payouts_provider.dart';

/// All-time profit share vs. paid out, per partner. A payout is cash taken from the business wallet.
class PartnerPayoutsDialog extends ConsumerWidget {
  final String businessId;
  const PartnerPayoutsDialog({super.key, required this.businessId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(payoutSummaryProvider(businessId));
    final recent = ref.watch(recentPayoutsProvider(businessId));
    return AlertDialog(
      title: const Text('Partner payouts'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              const Text('Share is each partner\'s part of all-time profit. A payout reduces the business wallet.',
                  style: TextStyle(fontSize: 12, color: KColors.textMuted)),
              summary.when(
                data: (rows) => Column(
                  spacing: 8,
                  children: [for (final s in rows) _SummaryRow(businessId: businessId, s: s)],
                ),
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => const Text('Could not load. Run fix_pack_14.sql in Supabase first.'),
              ),
              const Divider(),
              const Text('Recent payouts', style: TextStyle(fontWeight: FontWeight.bold)),
              recent.when(
                data: (rows) => rows.isEmpty
                    ? const Text('None yet.')
                    : Column(children: [for (final p in rows) _PayoutRow(businessId: businessId, p: p)]),
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
    );
  }
}

class _SummaryRow extends ConsumerWidget {
  final String businessId;
  final PartnerPayoutSummary s;
  const _SummaryRow({required this.businessId, required this.s});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${s.name} (${s.percent.toStringAsFixed(s.percent % 1 == 0 ? 0 : 1)}%)',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(
                'Share ${MoneyInput.pkr(s.share)}  •  Paid ${MoneyInput.pkr(s.paid)}',
                style: const TextStyle(fontSize: 12, color: KColors.textSecondary),
              ),
              Text(
                'Remaining ${MoneyInput.pkr(s.remaining)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: s.remaining > 0 ? KColors.profit : KColors.textMuted,
                ),
              ),
            ],
          ),
        ),
        TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => _PayDialog(businessId: businessId, s: s),
          ),
          child: const Text('Pay'),
        ),
      ],
    );
  }
}

class _PayoutRow extends ConsumerWidget {
  final String businessId;
  final PartnerPayout p;
  const _PayoutRow({required this.businessId, required this.p});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final date = p.createdAt == null ? '' : DateFormat('d MMM yy').format(p.createdAt!);
    return Row(
      children: [
        Expanded(
          child: Text('${p.name}  •  $date${p.note.isEmpty ? '' : '  •  ${p.note}'}',
              maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
        ),
        Text(MoneyInput.pkr(p.amount), style: const TextStyle(fontWeight: FontWeight.w600)),
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: 'Delete',
          icon: const Icon(Icons.delete_outline, size: 18, color: KColors.expense),
          onPressed: () async {
            final ok = await confirmDialog(
              context,
              title: 'Delete payout',
              message: 'Delete this ${MoneyInput.pkr(p.amount)} payout to ${p.name}? The money returns to the wallet.',
              confirmLabel: 'Delete',
              destructive: true,
            );
            if (!ok || !context.mounted) return;
            await runSafely(
              () => ref.read(payoutActionsProvider).delete(businessId: businessId, id: p.id),
              successMessage: 'Payout deleted',
              failureMessage: 'Could not delete the payout.',
            );
          },
        ),
      ],
    );
  }
}

class _PayDialog extends ConsumerStatefulWidget {
  final String businessId;
  final PartnerPayoutSummary s;
  const _PayDialog({required this.businessId, required this.s});

  @override
  ConsumerState<_PayDialog> createState() => _PayDialogState();
}

class _PayDialogState extends ConsumerState<_PayDialog> {
  late final TextEditingController _amount;
  final _note = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(text: widget.s.remaining > 0 ? MoneyInput.format(widget.s.remaining) : '');
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final ok = await runSafely(
      () => ref.read(payoutActionsProvider).add(
        businessId: widget.businessId,
        memberId: widget.s.memberId,
        partnerName: widget.s.name,
        amount: MoneyInput.parseAmount(_amount.text),
        note: _note.text,
      ),
      successMessage: 'Payout saved',
      failureMessage: 'Could not save the payout.',
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Pay ${widget.s.name}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            decoration: const InputDecoration(labelText: 'Amount (PKR)'),
          ),
          TextField(controller: _note, maxLength: 200, decoration: const InputDecoration(labelText: 'Note (optional)')),
        ],
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Save'),
        ),
      ],
    );
  }
}
