import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../utils/constants/colors.dart';
import '../../../utils/extensions/context_extensions.dart';
import '../../../utils/helpers/confirm_dialog.dart';
import '../../../utils/helpers/money_input.dart';
import '../../../utils/helpers/safe_action.dart';
import '../../dashboard/providers/dashboard_provider.dart';
import '../providers/supplier_settlement_provider.dart';

/// Lets you pick which orders you have paid your wholesaler for.
class SettleSupplierSheet extends ConsumerStatefulWidget {
  final String businessId;

  const SettleSupplierSheet({super.key, required this.businessId});

  @override
  ConsumerState<SettleSupplierSheet> createState() => _SettleSupplierSheetState();
}

class _SettleSupplierSheetState extends ConsumerState<SettleSupplierSheet> {
  final Set<String> _selected = {};
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final unpaid = ref.watch(unpaidSalesProvider(widget.businessId));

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
        child: unpaid.when(
          loading: () => const SizedBox(height: 120, child: Center(child: CircularProgressIndicator())),
          error: (e, st) => Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              const Text('Could not load unpaid orders.'),
              ElevatedButton(
                onPressed: () => ref.invalidate(unpaidSalesProvider(widget.businessId)),
                child: const Text('Retry'),
              ),
            ],
          ),
          data: (sales) {
            if (sales.isEmpty) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 12,
                children: [
                  Text('Settle Supplier', style: context.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const Text('Nothing is owed to the supplier.'),
                ],
              );
            }

            final allIds = sales.map((s) => s.id).toSet();
            final selectedSales = sales.where((s) => _selected.contains(s.id)).toList();
            final selectedTotal = selectedSales.fold<double>(0, (sum, s) => sum + s.toyCost);
            final allTotal = sales.fold<double>(0, (sum, s) => sum + s.toyCost);
            final allSelected = selectedSales.length == sales.length;

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Text('Settle Supplier', style: context.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                Text(
                  'Tick the orders you have paid your wholesaler for. Total owed: ${MoneyInput.pkr(allTotal)}',
                  style: context.textTheme.bodySmall?.copyWith(color: KColors.textSecondary),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: _saving
                        ? null
                        : () => setState(() {
                            if (allSelected) {
                              _selected.clear();
                            } else {
                              _selected
                                ..clear()
                                ..addAll(allIds);
                            }
                          }),
                    child: Text(allSelected ? 'Clear selection' : 'Select all'),
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: sales.length,
                    separatorBuilder: (context, index) => const Divider(height: 1, color: KColors.surfaceSubtle),
                    itemBuilder: (context, index) {
                      final s = sales[index];
                      return CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        value: _selected.contains(s.id),
                        onChanged: _saving
                            ? null
                            : (v) => setState(() {
                                if (v == true) {
                                  _selected.add(s.id);
                                } else {
                                  _selected.remove(s.id);
                                }
                              }),
                        title: Text('${s.toyName} × ${s.quantity}', maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(
                          s.createdAt == null ? '' : DateFormat('d MMM yyyy').format(s.createdAt!.toLocal()),
                        ),
                        secondary: Text(MoneyInput.pkr(s.toyCost), style: const TextStyle(fontWeight: FontWeight.w600)),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 4),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: KColors.debt,
                    foregroundColor: KColors.kWhite,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: (_saving || selectedSales.isEmpty)
                      ? null
                      : () => _settle(selectedSales.map((s) => s.id).toList(), selectedTotal),
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: KColors.kWhite),
                        )
                      : Text(
                          selectedSales.isEmpty
                              ? 'Select orders to settle'
                              : 'Mark ${selectedSales.length} paid (${MoneyInput.pkr(selectedTotal)})',
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _settle(List<String> ids, double total) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Settle supplier',
      message:
          'Mark ${ids.length} order(s), ${MoneyInput.pkr(total)}, as paid to the supplier? This reduces Wallet Cash.',
      confirmLabel: 'Mark as paid',
    );
    if (!confirmed || !mounted) return;

    setState(() => _saving = true);
    final ok = await runSafely(
      () => ref.read(dashboardFinancialsProvider.notifier).markSalesPaid(ids),
      successMessage: 'Supplier settled',
      failureMessage: 'Could not settle the supplier.',
    );
    if (!mounted) return;
    ref.invalidate(unpaidSalesProvider(widget.businessId));
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }
}
