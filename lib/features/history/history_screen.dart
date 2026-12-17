import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:intl/intl.dart';

import '../../utils/constants/colors.dart';
import '../../utils/extensions/context_extensions.dart';
import '../../utils/helpers/confirm_dialog.dart';
import '../../utils/helpers/money_input.dart';
import '../../utils/helpers/safe_action.dart';
import '../dashboard/providers/dashboard_provider.dart';
import '../dashboard/utils/financial_calculator.dart';
import '../expense/models/expense_record.dart';
import '../sales/models/order_status.dart';
import '../sales/models/sale_record.dart';
import 'providers/history_provider.dart';
import 'widgets/edit_expense_dialog.dart';
import 'widgets/edit_sale_dialog.dart';

String _fmtDate(DateTime? d) => d == null ? '' : DateFormat('d MMM yyyy, h:mm a').format(d.toLocal());

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final business = ref.watch(activeBusinessProvider);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: KColors.background,
        appBar: AppBar(
          backgroundColor: KColors.surface,
          elevation: 0,
          title: Text(business == null ? 'History' : '${business.name} history'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Sales'),
              Tab(text: 'Expenses'),
            ],
          ),
        ),
        body: business == null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 12,
                  children: [
                    const Text('Open the dashboard first.'),
                    ElevatedButton(onPressed: () => context.go('/dashboard'), child: const Text('Go to dashboard')),
                  ],
                ),
              )
            : TabBarView(
                children: [
                  _SalesTab(businessId: business.id),
                  _ExpensesTab(businessId: business.id),
                ],
              ),
      ),
    );
  }
}

class _SalesTab extends ConsumerWidget {
  final String businessId;

  const _SalesTab({required this.businessId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(historySalesProvider(businessId));

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(historySalesProvider(businessId));
        await ref.read(historySalesProvider(businessId).future);
      },
      child: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text('Could not load sales.', textAlign: TextAlign.center),
            TextButton(onPressed: () => ref.invalidate(historySalesProvider(businessId)), child: const Text('Retry')),
          ],
        ),
        data: (sales) {
          if (sales.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(24),
              children: const [Center(child: Text('No sales yet.'))],
            );
          }
          final hitLimit = sales.length >= historyLimit;
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: sales.length + (hitLimit ? 1 : 0),
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              if (index == sales.length) {
                return const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('Showing the newest $historyLimit sales.', textAlign: TextAlign.center),
                );
              }
              return _SaleTile(sale: sales[index], businessId: businessId);
            },
          );
        },
      ),
    );
  }
}

class _SaleTile extends ConsumerWidget {
  final SaleRecord sale;
  final String businessId;

  const _SaleTile({required this.sale, required this.businessId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      color: KColors.surface,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  '${sale.toyName} × ${sale.quantity}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                Text(
                  '${MoneyInput.pkr(sale.sellingPrice)} sold  •  cost ${MoneyInput.pkr(sale.toyCost)}${sale.otherCost > 0 ? ' + ${MoneyInput.pkr(sale.otherCost)}' : ''}  •  profit ${MoneyInput.pkr(sale.profit)}',
                  style: context.textTheme.bodySmall?.copyWith(color: KColors.textSecondary),
                ),
                Text(_fmtDate(sale.createdAt), style: context.textTheme.bodySmall?.copyWith(color: KColors.textMuted)),
                if (sale.customerName.isNotEmpty || sale.customerPhone.isNotEmpty)
                  Text(
                    [sale.customerName, sale.customerPhone].where((e) => e.isNotEmpty).join('  •  '),
                    style: context.textTheme.bodySmall?.copyWith(color: KColors.textSecondary),
                  ),
                if (sale.orderStatus != OrderStatus.delivered)
                  Row(
                    spacing: 8,
                    children: [
                      Text(
                        OrderStatus.label(sale.orderStatus),
                        style: context.textTheme.bodySmall?.copyWith(
                          color: sale.orderStatus == OrderStatus.returned ? KColors.expense : KColors.debt,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (sale.orderStatus == OrderStatus.pending)
                        InkWell(
                          onTap: () => runSafely(
                            () => ref
                                .read(historyActionsProvider)
                                .setSaleStatus(businessId: businessId, id: sale.id, status: OrderStatus.delivered),
                            successMessage: 'Marked as delivered',
                            failureMessage: 'Could not update the order.',
                          ),
                          child: Text(
                            'Mark delivered',
                            style: context.textTheme.bodySmall?.copyWith(
                              color: KColors.primary,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                    ],
                  ),
                if (!sale.isToyCostPaid)
                  Text(
                    'Supplier not paid',
                    style: context.textTheme.bodySmall?.copyWith(color: KColors.debt, fontWeight: FontWeight.w600),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined, size: 20, color: KColors.textSecondary),
            onPressed: () => showDialog(
              context: context,
              builder: (_) => EditSaleDialog(businessId: businessId, sale: sale),
            ),
          ),
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_outline, size: 20, color: KColors.expense),
            onPressed: () async {
              final confirmed = await confirmDialog(
                context,
                title: 'Delete sale',
                message: "Delete the sale '${sale.toyName} × ${sale.quantity}'? Dashboard totals will change.",
                confirmLabel: 'Delete',
                destructive: true,
              );
              if (!confirmed || !context.mounted) return;
              await runSafely(
                () => ref.read(historyActionsProvider).deleteSale(businessId: businessId, id: sale.id),
                successMessage: 'Sale deleted',
                failureMessage: 'Could not delete the sale.',
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ExpensesTab extends ConsumerWidget {
  final String businessId;

  const _ExpensesTab({required this.businessId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(historyExpensesProvider(businessId));

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(historyExpensesProvider(businessId));
        await ref.read(historyExpensesProvider(businessId).future);
      },
      child: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text('Could not load expenses.', textAlign: TextAlign.center),
            TextButton(
              onPressed: () => ref.invalidate(historyExpensesProvider(businessId)),
              child: const Text('Retry'),
            ),
          ],
        ),
        data: (expenses) {
          if (expenses.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(24),
              children: const [Center(child: Text('No expenses yet.'))],
            );
          }
          final hitLimit = expenses.length >= historyLimit;
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: expenses.length + (hitLimit ? 1 : 0),
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              if (index == expenses.length) {
                return const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('Showing the newest $historyLimit expenses.', textAlign: TextAlign.center),
                );
              }
              return _ExpenseTile(expense: expenses[index], businessId: businessId);
            },
          );
        },
      ),
    );
  }
}

class _ExpenseTile extends ConsumerWidget {
  final ExpenseRecord expense;
  final String businessId;

  const _ExpenseTile({required this.expense, required this.businessId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isCapital = expense.expenseType == FinancialCalculator.capitalCategory;
    final isOwed = !isCapital && expense.paidBy != FinancialCalculator.walletPayer && !expense.isReimbursed;

    return Container(
      color: KColors.surface,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  expense.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                Text(
                  '${MoneyInput.pkr(expense.amount)}  •  ${isCapital ? 'Deposit by' : 'Paid by'} ${expense.paidBy}',
                  style: context.textTheme.bodySmall?.copyWith(
                    color: isCapital ? KColors.profit : KColors.textSecondary,
                  ),
                ),
                Text(
                  _fmtDate(expense.createdAt),
                  style: context.textTheme.bodySmall?.copyWith(color: KColors.textMuted),
                ),
                if (isOwed)
                  Text(
                    'Owed to ${expense.paidBy}',
                    style: context.textTheme.bodySmall?.copyWith(
                      color: KColors.reimbursement,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined, size: 20, color: KColors.textSecondary),
            onPressed: () => showDialog(
              context: context,
              builder: (_) => EditExpenseDialog(businessId: businessId, expense: expense),
            ),
          ),
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_outline, size: 20, color: KColors.expense),
            onPressed: () async {
              final confirmed = await confirmDialog(
                context,
                title: 'Delete expense',
                message: "Delete '${expense.title}' (${MoneyInput.pkr(expense.amount)})? Dashboard totals will change.",
                confirmLabel: 'Delete',
                destructive: true,
              );
              if (!confirmed || !context.mounted) return;
              await runSafely(
                () => ref.read(historyActionsProvider).deleteExpense(businessId: businessId, id: expense.id),
                successMessage: 'Expense deleted',
                failureMessage: 'Could not delete the expense.',
              );
            },
          ),
        ],
      ),
    );
  }
}
