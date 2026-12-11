import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/legacy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../data/services/local_storage_service.dart';
import '../../../../features/dashboard/models/business.dart';
import '../../../../features/dashboard/models/financial_state.dart';
import '../../../../features/dashboard/models/partner_member.dart';
import '../../../../features/dashboard/utils/financial_calculator.dart';
import '../models/stats_period.dart';

final businessesListProvider = FutureProvider<List<Business>>((ref) async {
  final res = await Supabase.instance.client.from('businesses').select();
  return (res as List).map((e) => Business.fromMap(e)).toList();
});

final activeBusinessProvider = StateNotifierProvider<ActiveBusinessNotifier, Business?>((ref) {
  return ActiveBusinessNotifier();
});

class ActiveBusinessNotifier extends StateNotifier<Business?> {
  ActiveBusinessNotifier() : super(null);

  void select(Business b) {
    StorageService.saveSelectedBusiness(b.id);
    state = b;
  }
}

/// Period for the Sales / Toy cost / Expenses / Profit cards. After changing it, call refresh().
final selectedPeriodProvider = StateProvider<StatsPeriod>((ref) => StatsPeriod.thisMonth);

/// Days picked for StatsPeriod.custom.
final customRangeProvider = StateProvider<CustomRange?>((ref) => null);

final dashboardFinancialsProvider = StateNotifierProvider<DashboardFinancialsNotifier, FinancialState>((ref) {
  final business = ref.watch(activeBusinessProvider);
  return DashboardFinancialsNotifier(
    business?.id,
    () => ref.read(selectedPeriodProvider),
    () => ref.read(customRangeProvider),
  );
});

class DashboardFinancialsNotifier extends StateNotifier<FinancialState> {
  final String? businessId;
  final StatsPeriod Function() _readPeriod;
  final CustomRange? Function() _readCustom;
  final _supabase = Supabase.instance.client;

  DashboardFinancialsNotifier(this.businessId, this._readPeriod, this._readCustom)
    : super(const FinancialState(isLoading: true)) {
    if (businessId != null) refresh();
  }

  Future<void> refresh() async {
    if (businessId == null) return;
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final range = _readPeriod().range(DateTime.now(), custom: _readCustom());

      // Totals are computed by the database (business_totals), so no row limit applies.
      final totalsRes = await _supabase.rpc(
        'business_totals',
        params: {
          'p_business_id': businessId,
          'p_from': range.from?.toUtc().toIso8601String(),
          'p_to': range.to?.toUtc().toIso8601String(),
        },
      );
      final members = await _supabase
          .from('business_members')
          .select('id, partner_name')
          .eq('business_id', businessId!);

      // The notifier is recreated when the business changes; ignore results for an old one.
      if (!mounted) return;

      final rows = totalsRes as List;
      if (rows.isEmpty) throw StateError('business_totals returned no rows');
      final totals = FinancialTotals.fromMap(rows.first as Map<String, dynamic>);
      final partners = (members as List)
          .map((m) => PartnerMember.fromMap(m as Map<String, dynamic>))
          .where((p) => p.name.isNotEmpty)
          .toList();

      state = state.copyWith(
        walletCash: totals.walletCash,
        pendingToyCost: totals.pendingToyCost,
        pendingReimbursements: totals.pendingReimbursements,
        periodSales: totals.periodSales,
        periodToyCost: totals.periodToyCost,
        periodExpenses: totals.periodExpenses,
        periodProfit: totals.periodProfit,
        partners: partners,
        isLoading: false,
      );
    } on PostgrestException catch (e) {
      debugPrint('Dashboard refresh failed: ${e.code} ${e.message}');
      if (!mounted) return;
      // PGRST202 / 42883: the SQL function does not exist yet.
      final missingFunction = e.code == 'PGRST202' || e.code == '42883';
      state = state.copyWith(
        isLoading: false,
        errorMessage: missingFunction
            ? 'Database update needed: run fix_pack_4.sql in Supabase, then tap Retry.'
            : 'Could not load the latest numbers. Check your connection and tap Retry.',
      );
    } catch (e) {
      debugPrint('Dashboard refresh failed: $e');
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Could not load the latest numbers. Check your connection and tap Retry.',
      );
    }
  }

  /// Marks the given sales as paid to the supplier (the wholesaler).
  /// Throws on failure; call through runSafely().
  Future<void> markSalesPaid(List<String> saleIds) async {
    if (businessId == null || saleIds.isEmpty) return;
    await _supabase
        .from('sales')
        .update({'is_toy_cost_paid': true})
        .eq('business_id', businessId!)
        .inFilter('id', saleIds);
    await refresh();
  }

  /// Marks every pending expense paid by ONE partner as reimbursed.
  /// Pass [memberId] when known; older expenses without a partner id are matched by [name].
  /// Capital deposits and Business Wallet expenses are never touched.
  /// Throws on failure; call through runSafely().
  Future<void> reimbursePartner({String? memberId, required String name}) async {
    if (businessId == null) return;
    const pending = 'is_reimbursed.is.false,is_reimbursed.is.null';
    if (memberId != null) {
      await _supabase
          .from('expenses')
          .update({'is_reimbursed': true})
          .eq('business_id', businessId!)
          .neq('paid_by', FinancialCalculator.walletPayer)
          .neq('expense_type', FinancialCalculator.capitalCategory)
          .or(pending)
          .eq('paid_by_member_id', memberId);
    } else {
      await _supabase
          .from('expenses')
          .update({'is_reimbursed': true})
          .eq('business_id', businessId!)
          .neq('paid_by', FinancialCalculator.walletPayer)
          .neq('expense_type', FinancialCalculator.capitalCategory)
          .or(pending)
          .eq('paid_by', name)
          .filter('paid_by_member_id', 'is', null);
    }
    await refresh();
  }
}
