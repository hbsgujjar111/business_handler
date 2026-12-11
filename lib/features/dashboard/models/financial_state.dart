import 'partner_member.dart';

class FinancialState {
  /// Balances: always all-time.
  final double walletCash;
  final double pendingToyCost;
  final double pendingReimbursements;

  /// Figures for the selected period (see StatsPeriod).
  final double periodSales;
  final double periodToyCost;
  final double periodOtherCost;
  final double periodExpenses;
  final double periodProfit;

  final List<PartnerMember> partners;
  final bool isLoading;

  /// Set when the last refresh failed. Cleared on the next refresh.
  final String? errorMessage;

  const FinancialState({
    this.walletCash = 0,
    this.pendingToyCost = 0,
    this.pendingReimbursements = 0,
    this.periodSales = 0,
    this.periodToyCost = 0,
    this.periodOtherCost = 0,
    this.periodExpenses = 0,
    this.periodProfit = 0,
    this.partners = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  /// Cash left if you paid the supplier and all partners right now.
  double get netPosition => walletCash - pendingToyCost - pendingReimbursements;

  FinancialState copyWith({
    double? walletCash,
    double? pendingToyCost,
    double? pendingReimbursements,
    double? periodSales,
    double? periodToyCost,
    double? periodOtherCost,
    double? periodExpenses,
    double? periodProfit,
    List<PartnerMember>? partners,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return FinancialState(
      walletCash: walletCash ?? this.walletCash,
      pendingToyCost: pendingToyCost ?? this.pendingToyCost,
      pendingReimbursements: pendingReimbursements ?? this.pendingReimbursements,
      periodSales: periodSales ?? this.periodSales,
      periodToyCost: periodToyCost ?? this.periodToyCost,
      periodOtherCost: periodOtherCost ?? this.periodOtherCost,
      periodExpenses: periodExpenses ?? this.periodExpenses,
      periodProfit: periodProfit ?? this.periodProfit,
      partners: partners ?? this.partners,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
