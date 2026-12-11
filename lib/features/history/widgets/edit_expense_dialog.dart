import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../utils/helpers/money_input.dart';
import '../../../utils/helpers/safe_action.dart';
import '../../dashboard/providers/dashboard_provider.dart';
import '../../dashboard/utils/financial_calculator.dart';
import '../../expense/models/expense_record.dart';
import '../../expense/providers/expense_form_provider.dart';
import '../../expense/utils/payer_option.dart';
import '../providers/history_provider.dart';

class EditExpenseDialog extends ConsumerStatefulWidget {
  final String businessId;
  final ExpenseRecord expense;

  const EditExpenseDialog({super.key, required this.businessId, required this.expense});

  @override
  ConsumerState<EditExpenseDialog> createState() => _EditExpenseDialogState();
}

class _EditExpenseDialogState extends ConsumerState<EditExpenseDialog> {
  late final TextEditingController _title;
  late final TextEditingController _amount;
  late String _category;

  /// PayerOption.key; set on the first build once the partner list is known.
  String? _payerKey;
  late bool _reimbursed;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.expense.title);
    _amount = TextEditingController(text: MoneyInput.format(widget.expense.amount));
    _category = widget.expense.expenseType;
    _reimbursed = widget.expense.isReimbursed;
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    super.dispose();
  }

  List<PayerOption> _options() {
    final partners = ref.read(dashboardFinancialsProvider).partners;
    return PayerOption.build(partners, legacyName: widget.expense.paidBy);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final ok = await runSafely(
      () async {
        final title = _title.text.trim();
        final amount = MoneyInput.parseAmount(_amount.text);
        if (title.isEmpty) throw const FormatException('Enter a description');
        if (amount == null || amount <= 0) throw const FormatException('Enter an amount greater than 0');
        final options = _options();
        final payer = options.firstWhere(
          (o) => o.key == _payerKey,
          orElse: () =>
              PayerOption.forExpense(options, paidBy: widget.expense.paidBy, memberId: widget.expense.paidByMemberId),
        );
        await ref
            .read(historyActionsProvider)
            .updateExpense(
              businessId: widget.businessId,
              id: widget.expense.id,
              title: title,
              amount: amount,
              expenseType: _category,
              paidBy: payer.paidBy,
              paidByMemberId: payer.memberId,
              // Wallet expenses are always settled, as when they are first recorded.
              isReimbursed: payer.isWallet ? true : _reimbursed,
            );
      },
      successMessage: 'Expense updated',
      failureMessage: 'Could not update the expense.',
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
    // Rebuild when the partner list loads or changes.
    ref.watch(dashboardFinancialsProvider.select((s) => s.partners));
    final options = _options();
    _payerKey ??= PayerOption.forExpense(
      options,
      paidBy: widget.expense.paidBy,
      memberId: widget.expense.paidByMemberId,
    ).key;
    // Legacy names that are not partners get their own entry in [options].
    final selectedKey = options.any((o) => o.key == _payerKey) ? _payerKey! : PayerOption.wallet.key;
    final selected = options.firstWhere((o) => o.key == selectedKey);

    final categories = <String>{...expenseCategories, _category}.toList();
    final showReimbursed = !selected.isWallet && _category != FinancialCalculator.capitalCategory;

    return AlertDialog(
      title: const Text('Edit expense'),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _category,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Expense Category'),
                items: categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: _saving ? null : (v) => setState(() => _category = v ?? _category),
              ),
              TextField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              TextField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                decoration: const InputDecoration(labelText: 'Amount (PKR)'),
              ),
              DropdownButtonFormField<String>(
                initialValue: selectedKey,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Paid By'),
                items: options.map((o) => DropdownMenuItem(value: o.key, child: Text(o.label))).toList(),
                onChanged: _saving ? null : (v) => setState(() => _payerKey = v ?? _payerKey),
              ),
              if (showReimbursed)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Already reimbursed to partner'),
                  value: _reimbursed,
                  onChanged: _saving ? null : (v) => setState(() => _reimbursed = v),
                ),
            ],
          ),
        ),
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
