/// Shared finance constants and parsing of the totals returned by the database.
///
/// The money maths itself runs in the SQL function `public.business_totals`
/// (see fix_pack_4.sql), so it is not limited to the first 1000 rows.
class FinancialCalculator {
  FinancialCalculator._();

  /// `paid_by` value for expenses paid from the business wallet.
  static const String walletPayer = 'Business Wallet';

  /// Expense category for cash a partner puts into the business (not an operating cost).
  static const String capitalCategory = 'Capital / Wallet Deposit';
}

/// One row returned by `business_totals`.
///
/// Balances (wallet, owed) are always all-time; the `period*` values follow the selected period.
class FinancialTotals {
  final double walletCash;
  final double pendingToyCost;
  final double pendingReimbursements;
  final double periodSales;
  final double periodToyCost;
  final double periodOtherCost;
  final double periodExpenses;
  final double periodProfit;

  const FinancialTotals({
    required this.walletCash,
    required this.pendingToyCost,
    required this.pendingReimbursements,
    required this.periodSales,
    required this.periodToyCost,
    this.periodOtherCost = 0,
    required this.periodExpenses,
    required this.periodProfit,
  });

  factory FinancialTotals.fromMap(Map<String, dynamic> m) => FinancialTotals(
    walletCash: _toDouble(m['wallet_cash']),
    pendingToyCost: _toDouble(m['pending_toy_cost']),
    pendingReimbursements: _toDouble(m['pending_reimbursements']),
    periodSales: _toDouble(m['period_sales']),
    periodToyCost: _toDouble(m['period_toy_cost']),
    periodOtherCost: _toDouble(m['period_other_cost']),
    periodExpenses: _toDouble(m['period_expenses']),
    periodProfit: _toDouble(m['period_profit']),
  );

  /// numeric columns can arrive as a number or as a string; anything else counts as 0.
  static double _toDouble(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v) ?? 0;
    return 0;
  }
}
