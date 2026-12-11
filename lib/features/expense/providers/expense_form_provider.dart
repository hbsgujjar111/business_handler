import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/legacy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../utils/helpers/money_input.dart';
import '../../dashboard/providers/dashboard_provider.dart';
import '../../dashboard/utils/financial_calculator.dart';
import '../utils/payer_option.dart';

/// Expense categories offered in the app (shared by the add and edit forms).
const List<String> expenseCategories = [
  FinancialCalculator.capitalCategory,
  'Marketing & Ads',
  'Courier & Shipping',
  'Packaging',
  'Tech & Hosting',
  'Shop Misc',
];

final expenseTitleControllerProvider = Provider.autoDispose<TextEditingController>((ref) {
  final c = TextEditingController();
  ref.onDispose(c.dispose);
  return c;
});

final expenseAmountControllerProvider = Provider.autoDispose<TextEditingController>((ref) {
  final c = TextEditingController();
  ref.onDispose(c.dispose);
  return c;
});

final selectedExpenseCategoryProvider = StateProvider.autoDispose<String>((ref) => 'Marketing & Ads');

/// Holds a PayerOption.key: 'wallet' or a partner id.
final selectedExpensePayerProvider = StateProvider.autoDispose<String>((ref) => PayerOption.wallet.key);

/// True while an expense is being saved (disables the Save button).
final isSavingExpenseProvider = StateProvider.autoDispose<bool>((ref) => false);

final expenseActionsProvider = Provider((ref) => ExpenseActions(ref));

class ExpenseActions {
  final Ref ref;

  ExpenseActions(this.ref);

  /// Throws [FormatException] for invalid input; any other error comes from Supabase.
  /// Call through runSafely().
  Future<void> submitExpense(String businessId) async {
    final title = ref.read(expenseTitleControllerProvider).text.trim();
    final amount = MoneyInput.parseAmount(ref.read(expenseAmountControllerProvider).text);
    final category = ref.read(selectedExpenseCategoryProvider);
    final payerKey = ref.read(selectedExpensePayerProvider);
    final partners = ref.read(dashboardFinancialsProvider).partners;
    final payer = PayerOption.build(partners).firstWhere((o) => o.key == payerKey, orElse: () => PayerOption.wallet);

    if (title.isEmpty) throw const FormatException('Enter a description');
    if (amount == null || amount <= 0) throw const FormatException('Enter an amount greater than 0');

    await Supabase.instance.client.from('expenses').insert({
      'business_id': businessId,
      'title': "$title ($category)",
      'expense_type': category,
      'amount': amount,
      'paid_by': payer.paidBy,
      'paid_by_member_id': payer.memberId,
      'is_reimbursed': payer.isWallet,
    });

    await ref.read(dashboardFinancialsProvider.notifier).refresh();
  }
}
