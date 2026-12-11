import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../utils/constants/colors.dart';
import '../../../utils/extensions/context_extensions.dart';
import '../../../utils/helpers/safe_action.dart';
import '../../dashboard/providers/dashboard_provider.dart';
import '../providers/expense_form_provider.dart';
import '../utils/payer_option.dart';

class RecordExpenseSheet extends ConsumerWidget {
  final String businessId;

  const RecordExpenseSheet({super.key, required this.businessId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final titleCtrl = ref.watch(expenseTitleControllerProvider);
    final amtCtrl = ref.watch(expenseAmountControllerProvider);
    final selectedCategory = ref.watch(selectedExpenseCategoryProvider);
    final selectedPayer = ref.watch(selectedExpensePayerProvider);
    final isSaving = ref.watch(isSavingExpenseProvider);
    final partners = ref.watch(dashboardFinancialsProvider).partners;

    final categories = expenseCategories;
    final payers = PayerOption.build(partners);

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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text("Record Store Expense", style: context.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            DropdownButtonFormField<String>(
              initialValue: selectedCategory,
              decoration: const InputDecoration(labelText: "Expense Category"),
              items: categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
              onChanged: (val) => ref.read(selectedExpenseCategoryProvider.notifier).state = val!,
            ),
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: "Description"),
            ),
            TextField(
              controller: amtCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              decoration: const InputDecoration(labelText: "Amount (PKR)"),
            ),
            DropdownButtonFormField<String>(
              initialValue: payers.any((o) => o.key == selectedPayer) ? selectedPayer : PayerOption.wallet.key,
              decoration: const InputDecoration(labelText: "Paid By"),
              items: payers.map((o) => DropdownMenuItem(value: o.key, child: Text(o.label))).toList(),
              onChanged: (val) => ref.read(selectedExpensePayerProvider.notifier).state = val!,
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: KColors.expense,
                foregroundColor: KColors.kWhite,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: isSaving
                  ? null
                  : () async {
                      ref.read(isSavingExpenseProvider.notifier).state = true;
                      final ok = await runSafely(
                        () => ref.read(expenseActionsProvider).submitExpense(businessId),
                        successMessage: 'Expense saved',
                        failureMessage: 'Could not save the expense.',
                      );
                      if (!context.mounted) return;
                      if (ok) {
                        Navigator.pop(context);
                      } else {
                        ref.read(isSavingExpenseProvider.notifier).state = false;
                      }
                    },
              child: isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: KColors.kWhite),
                    )
                  : const Text("Save Expense"),
            ),
          ],
        ),
      ),
    );
  }
}
