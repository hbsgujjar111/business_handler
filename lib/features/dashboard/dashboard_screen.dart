import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../data/services/local_storage_service.dart';
import '../../utils/constants/colors.dart';
import '../../utils/extensions/context_extensions.dart';
import '../authentication/providers/auth_provider.dart';
import '../expense/widgets/record_expense_sheet.dart';
import '../expense/widgets/reimburse_partners_sheet.dart';
import '../products/providers/product_provider.dart';
import '../products/widgets/sync_products_button.dart';
import '../sales/widgets/record_sale_sheet.dart';
import '../sales/widgets/settle_supplier_sheet.dart';
import 'models/business.dart';
import 'models/stats_period.dart';
import 'providers/dashboard_provider.dart';
import 'widgets/dashboard_grid_card.dart';
import 'widgets/dashboard_product_row.dart';
import 'widgets/best_sellers_card.dart';
import 'widgets/pending_orders_line.dart';
import 'widgets/profit_split_card.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  void _openResponsiveSheet(BuildContext context, Widget child) {
    if (context.isMobile) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: KColors.kTransparent,
        builder: (_) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: child,
        ),
      );
    } else {
      showDialog(
        context: context,
        builder: (_) => Dialog(backgroundColor: KColors.kTransparent, child: child),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final businessesAsync = ref.watch(businessesListProvider);
    final activeBusiness = ref.watch(activeBusinessProvider);
    final state = ref.watch(dashboardFinancialsProvider);
    final period = ref.watch(selectedPeriodProvider);
    final custom = ref.watch(customRangeProvider);
    final customLabel = custom == null
        ? 'Custom'
        : '${DateFormat('d MMM').format(custom.start)} - ${DateFormat('d MMM yy').format(custom.end)}';
    final notifier = ref.read(dashboardFinancialsProvider.notifier);

    return businessesAsync.when(
      data: (businesses) {
        if (businesses.isEmpty) {
          return const Scaffold(body: Center(child: Text("No business linked to this account.")));
        }

        if (activeBusiness == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            final savedId = StorageService.getSelectedBusiness();
            final initial = businesses.firstWhere((b) => b.id == savedId, orElse: () => businesses.first);
            ref.read(activeBusinessProvider.notifier).select(initial);
          });
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        final productsAsync = ref.watch(productsListProvider(activeBusiness.id));

        return Scaffold(
          backgroundColor: KColors.background,
          appBar: AppBar(
            backgroundColor: KColors.surface,
            elevation: 0,
            title: DropdownButtonHideUnderline(
              child: DropdownButton<Business>(
                // Falls back to the first business if the active one is no longer in the list.
                value: businesses.firstWhere((b) => b.id == activeBusiness.id, orElse: () => businesses.first),
                items: businesses.map<DropdownMenuItem<Business>>((Business b) {
                  return DropdownMenuItem<Business>(
                    value: b,
                    child: Text(b.name, style: context.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  );
                }).toList(),
                onChanged: (Business? val) {
                  if (val != null) ref.read(activeBusinessProvider.notifier).select(val);
                },
              ),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.history_rounded),
                tooltip: 'History',
                onPressed: () => context.push('/history'),
              ),
              IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: notifier.refresh),
              IconButton(
                icon: const Icon(Icons.logout_rounded),
                onPressed: () async {
                  await ref.read(authNotifierProvider.notifier).signOut();
                  if (context.mounted) context.go('/login');
                },
              ),
            ],
          ),
          body: Skeletonizer(
            enabled: state.isLoading,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: [
                    // --- 0. ERROR / DATA WARNING BANNERS ---
                    if (state.errorMessage != null)
                      _Banner(
                        color: KColors.expense,
                        icon: Icons.error_outline_rounded,
                        message: state.errorMessage!,
                        actionLabel: 'Retry',
                        onAction: notifier.refresh,
                      ),

                    // --- 1. BALANCES (always all-time) ---
                    Text(
                      "Balances (all time)",
                      style: context.textTheme.bodySmall?.copyWith(
                        color: KColors.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    GridView.count(
                      crossAxisCount: context.isMobile ? 2 : 4,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisExtent: 120,
                      children: [
                        DashboardGridCard(
                          title: "Wallet Cash",
                          amount: state.walletCash,
                          color: KColors.cash,
                          icon: Icons.account_balance_wallet_rounded,
                        ),
                        DashboardGridCard(
                          title: "After Paying Everyone",
                          amount: state.netPosition,
                          color: KColors.primary,
                          icon: Icons.account_balance_rounded,
                        ),
                        DashboardGridCard(
                          title: "Owed for Toys",
                          amount: state.pendingToyCost,
                          color: KColors.debt,
                          icon: Icons.inventory_2_rounded,
                        ),
                        DashboardGridCard(
                          title: "Owed to Partners",
                          amount: state.pendingReimbursements,
                          color: KColors.reimbursement,
                          icon: Icons.receipt_long_rounded,
                        ),
                      ],
                    ),

                    // --- 1b. PERIOD FILTER + PERIOD FIGURES ---
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        for (final p in StatsPeriod.values.where((p) => p != StatsPeriod.custom))
                          ChoiceChip(
                            label: Text(p.label),
                            selected: period == p,
                            onSelected: (_) {
                              ref.read(selectedPeriodProvider.notifier).state = p;
                              notifier.refresh();
                            },
                          ),
                        ChoiceChip(
                          avatar: const Icon(Icons.date_range, size: 16),
                          label: Text(customLabel),
                          selected: period == StatsPeriod.custom,
                          onSelected: (_) async {
                            final now = DateTime.now();
                            final picked = await showDateRangePicker(
                              context: context,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(now.year + 1, 12, 31),
                              initialDateRange: custom == null
                                  ? null
                                  : DateTimeRange(start: custom.start, end: custom.end),
                            );
                            if (picked == null) return;
                            ref.read(customRangeProvider.notifier).state = (start: picked.start, end: picked.end);
                            ref.read(selectedPeriodProvider.notifier).state = StatsPeriod.custom;
                            notifier.refresh();
                          },
                        ),
                      ],
                    ),
                    GridView.count(
                      crossAxisCount: context.isMobile ? 2 : 5,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisExtent: 120,
                      children: [
                        DashboardGridCard(
                          title: "Sales",
                          amount: state.periodSales,
                          color: KColors.cash,
                          icon: Icons.shopping_bag_rounded,
                        ),
                        DashboardGridCard(
                          title: "Toy Cost",
                          amount: state.periodToyCost,
                          color: KColors.debt,
                          icon: Icons.inventory_2_rounded,
                        ),
                        DashboardGridCard(
                          title: "Other Costs",
                          amount: state.periodOtherCost,
                          color: KColors.expense,
                          icon: Icons.local_shipping_outlined,
                        ),
                        DashboardGridCard(
                          title: "Expenses",
                          amount: state.periodExpenses,
                          color: KColors.expense,
                          icon: Icons.remove_circle_outline_rounded,
                        ),
                        DashboardGridCard(
                          title: "Profit",
                          amount: state.periodProfit,
                          color: KColors.profit,
                          icon: Icons.trending_up_rounded,
                        ),
                      ],
                    ),
                    ProfitSplitCard(
                      businessId: activeBusiness.id,
                      periodLabel: period == StatsPeriod.custom ? customLabel : period.label,
                    ),
                    BestSellersCard(
                      businessId: activeBusiness.id,
                      businessName: activeBusiness.name,
                      periodLabel: period == StatsPeriod.custom ? customLabel : period.label,
                    ),
                    PendingOrdersLine(businessId: activeBusiness.id),

                    // --- 2. ACTION BUTTONS ROW ---
                    Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: KColors.profit,
                              foregroundColor: KColors.kWhite,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                            label: const Text("Record Sale"),
                            onPressed: () =>
                                _openResponsiveSheet(context, RecordSaleSheet(businessId: activeBusiness.id)),
                          ),
                        ),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: KColors.expense,
                              foregroundColor: KColors.kWhite,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(Icons.remove_circle_outline_rounded, size: 18),
                            label: const Text("Add Expense"),
                            onPressed: () =>
                                _openResponsiveSheet(context, RecordExpenseSheet(businessId: activeBusiness.id)),
                          ),
                        ),
                      ],
                    ),

                    // --- 2b. SETTLEMENT BUTTONS (only when something is owed) ---
                    if (state.pendingToyCost > 0 || state.pendingReimbursements > 0)
                      Row(
                        spacing: 8,
                        children: [
                          if (state.pendingToyCost > 0)
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: KColors.debt,
                                  foregroundColor: KColors.kWhite,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                icon: const Icon(Icons.check_circle_outline, size: 18),
                                label: const Text("Settle Supplier"),
                                onPressed: () =>
                                    _openResponsiveSheet(context, SettleSupplierSheet(businessId: activeBusiness.id)),
                              ),
                            ),
                          if (state.pendingReimbursements > 0)
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: KColors.reimbursement,
                                  foregroundColor: KColors.kWhite,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                icon: const Icon(Icons.payments_outlined, size: 18),
                                label: const Text("Reimburse Partners"),
                                onPressed: () => _openResponsiveSheet(
                                  context,
                                  ReimbursePartnersSheet(businessId: activeBusiness.id),
                                ),
                              ),
                            ),
                        ],
                      ),

                    // --- 3. INLINE PRODUCT CATALOG SECTION ---
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: KColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: KColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 12,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                "Product Catalog${productsAsync.value == null ? '' : ' (${productsAsync.value!.length})'}",
                                style: context.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              SyncProductsButton(businessId: activeBusiness.id),
                            ],
                          ),
                          LastSyncLine(businessId: activeBusiness.id),
                          productsAsync.when(
                            data: (products) {
                              if (products.isEmpty) {
                                return const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 24),
                                  child: Center(
                                    child: Text(
                                      "No products yet. Add rows in your Google Sheet, then tap Sync Products.",
                                    ),
                                  ),
                                );
                              }
                              return ListView.separated(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: products.length,
                                separatorBuilder: (_, _) => const Divider(height: 1, color: KColors.surfaceSubtle),
                                itemBuilder: (context, index) => DashboardProductRow(product: products[index]),
                              );
                            },
                            loading: () => const Center(
                              child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()),
                            ),
                            error: (e, _) => const Text("Failed to load products. Pull refresh or try again."),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: [
                const Text("Could not load your businesses.", textAlign: TextAlign.center),
                ElevatedButton(onPressed: () => ref.invalidate(businessesListProvider), child: const Text("Retry")),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _Banner({required this.color, required this.icon, required this.message, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: .4)),
      ),
      child: Row(
        spacing: 10,
        children: [
          Icon(icon, size: 20, color: color),
          Expanded(child: Text(message, style: context.textTheme.bodySmall)),
          if (actionLabel != null) TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}
