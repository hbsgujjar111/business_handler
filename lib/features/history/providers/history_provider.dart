import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../sales/providers/pending_orders_provider.dart';
import '../../dashboard/providers/dashboard_provider.dart';
import '../../expense/models/expense_record.dart';
import '../../expense/providers/partner_balances_provider.dart';
import '../../sales/models/sale_record.dart';
import '../../sales/providers/supplier_settlement_provider.dart';

/// Newest records shown per tab. If a tab reaches this, older records are not listed.
const int historyLimit = 200;

final historySalesProvider = FutureProvider.autoDispose.family<List<SaleRecord>, String>((ref, businessId) async {
  final res = await Supabase.instance.client
      .from('sales')
      .select()
      .eq('business_id', businessId)
      .order('created_at', ascending: false)
      .limit(historyLimit);
  return (res as List).map((e) => SaleRecord.fromMap(e as Map<String, dynamic>)).toList();
});

final historyExpensesProvider = FutureProvider.autoDispose.family<List<ExpenseRecord>, String>((ref, businessId) async {
  final res = await Supabase.instance.client
      .from('expenses')
      .select()
      .eq('business_id', businessId)
      .order('created_at', ascending: false)
      .limit(historyLimit);
  return (res as List).map((e) => ExpenseRecord.fromMap(e as Map<String, dynamic>)).toList();
});

final historyActionsProvider = Provider((ref) => HistoryActions(ref));

/// All methods throw on failure; call them through runSafely().
class HistoryActions {
  final Ref ref;

  HistoryActions(this.ref);

  Future<void> updateSale({
    required String businessId,
    required String id,
    required int quantity,
    required double sellingPrice,
    required double toyCost,
    required double otherCost,
    required String customerName,
    required String customerPhone,
    required String orderStatus,
    required bool isToyCostPaid,
  }) async {
    await Supabase.instance.client
        .from('sales')
        .update({
          'quantity': quantity,
          'selling_price': sellingPrice,
          'toy_cost': toyCost,
          'other_cost': otherCost,
          'customer_name': customerName,
          'customer_phone': customerPhone,
          'order_status': orderStatus,
          'is_toy_cost_paid': isToyCostPaid,
        })
        .eq('id', id)
        .eq('business_id', businessId);
    await _afterChange(businessId);
  }

  Future<void> setSaleStatus({required String businessId, required String id, required String status}) async {
    await Supabase.instance.client.from('sales').update({'order_status': status}).eq('id', id).eq('business_id', businessId);
    await _afterChange(businessId);
  }

  Future<void> deleteSale({required String businessId, required String id}) async {
    await Supabase.instance.client.from('sales').delete().eq('id', id).eq('business_id', businessId);
    await _afterChange(businessId);
  }

  Future<void> updateExpense({
    required String businessId,
    required String id,
    required String title,
    required double amount,
    required String expenseType,
    required String paidBy,
    String? paidByMemberId,
    required bool isReimbursed,
  }) async {
    await Supabase.instance.client
        .from('expenses')
        .update({
          'title': title,
          'amount': amount,
          'expense_type': expenseType,
          'paid_by': paidBy,
          'paid_by_member_id': paidByMemberId,
          'is_reimbursed': isReimbursed,
        })
        .eq('id', id)
        .eq('business_id', businessId);
    await _afterChange(businessId);
  }

  Future<void> deleteExpense({required String businessId, required String id}) async {
    await Supabase.instance.client.from('expenses').delete().eq('id', id).eq('business_id', businessId);
    await _afterChange(businessId);
  }

  Future<void> _afterChange(String businessId) async {
    ref.invalidate(historySalesProvider(businessId));
    ref.invalidate(historyExpensesProvider(businessId));
    ref.invalidate(unpaidSalesProvider(businessId));
    ref.invalidate(partnerBalancesProvider(businessId));
    ref.invalidate(pendingOrdersProvider(businessId));
    await ref.read(dashboardFinancialsProvider.notifier).refresh();
  }
}
