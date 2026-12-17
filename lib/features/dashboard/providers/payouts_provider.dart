import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/partner_payout.dart';
import 'dashboard_provider.dart';

final payoutSummaryProvider = FutureProvider.autoDispose.family<List<PartnerPayoutSummary>, String>((
  ref,
  businessId,
) async {
  final res = await Supabase.instance.client.rpc('partner_payout_summary', params: {'p_business_id': businessId});
  return (res as List).map((e) => PartnerPayoutSummary.fromMap(Map<String, dynamic>.from(e as Map))).toList();
});

final recentPayoutsProvider = FutureProvider.autoDispose.family<List<PartnerPayout>, String>((ref, businessId) async {
  final res = await Supabase.instance.client
      .from('partner_payouts')
      .select()
      .eq('business_id', businessId)
      .order('created_at', ascending: false)
      .limit(10);
  return (res as List).map((e) => PartnerPayout.fromMap(Map<String, dynamic>.from(e as Map))).toList();
});

final payoutActionsProvider = Provider((ref) => PayoutActions(ref));

class PayoutActions {
  final Ref ref;
  PayoutActions(this.ref);

  /// Throws [FormatException] for bad input. Call through runSafely().
  Future<void> add({
    required String businessId,
    required String memberId,
    required String partnerName,
    required double? amount,
    required String note,
  }) async {
    if (amount == null || amount <= 0) throw const FormatException('Enter an amount greater than 0');
    if (note.trim().length > 200) throw const FormatException('Note is too long (200 characters max)');
    await Supabase.instance.client.from('partner_payouts').insert({
      'business_id': businessId,
      'member_id': memberId.isEmpty ? null : memberId,
      'partner_name': partnerName,
      'amount': amount,
      'note': note.trim(),
    });
    await _after(businessId);
  }

  Future<void> delete({required String businessId, required String id}) async {
    await Supabase.instance.client.from('partner_payouts').delete().eq('id', id).eq('business_id', businessId);
    await _after(businessId);
  }

  Future<void> _after(String businessId) async {
    ref.invalidate(payoutSummaryProvider(businessId));
    ref.invalidate(recentPayoutsProvider(businessId));
    await ref.read(dashboardFinancialsProvider.notifier).refresh(); // wallet changes
  }
}
