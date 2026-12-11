import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/partner_balance.dart';

/// What each partner is still owed (computed by the database, biggest first).
final partnerBalancesProvider = FutureProvider.autoDispose.family<List<PartnerBalance>, String>((
  ref,
  businessId,
) async {
  final res = await Supabase.instance.client.rpc('partner_balances', params: {'p_business_id': businessId});
  return (res as List).map((e) => PartnerBalance.fromMap(e as Map<String, dynamic>)).toList();
});
