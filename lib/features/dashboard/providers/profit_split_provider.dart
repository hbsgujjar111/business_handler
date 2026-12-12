import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/partner_share.dart';
import 'dashboard_provider.dart';

/// Each partner's share of the selected period's profit. Reloads when the period or the totals change.
/// Returns an empty list if fix_pack_8.sql has not been run, so the dashboard just hides the card.
final profitSplitProvider = FutureProvider.autoDispose.family<List<PartnerShare>, String>((ref, businessId) async {
  ref.watch(dashboardFinancialsProvider.select((s) => s.periodProfit));
  final period = ref.watch(selectedPeriodProvider);
  final range = period.range(DateTime.now(), custom: ref.watch(customRangeProvider));
  try {
    final res = await Supabase.instance.client.rpc(
      'partner_profit_split',
      params: {
        'p_business_id': businessId,
        'p_from': range.from?.toUtc().toIso8601String(),
        'p_to': range.to?.toUtc().toIso8601String(),
      },
    );
    return (res as List).map((e) => PartnerShare.fromMap(Map<String, dynamic>.from(e as Map))).toList();
  } catch (_) {
    return const [];
  }
});
