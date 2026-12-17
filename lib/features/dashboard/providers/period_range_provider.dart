import 'package:hooks_riverpod/hooks_riverpod.dart';

import 'dashboard_provider.dart';

/// [from, to) of the selected period (null/null = all time), as sent to the SQL functions.
final periodRangeProvider = Provider.autoDispose<({DateTime? from, DateTime? to})>((ref) {
  final period = ref.watch(selectedPeriodProvider);
  final custom = ref.watch(customRangeProvider);
  return period.range(DateTime.now(), custom: custom);
});
