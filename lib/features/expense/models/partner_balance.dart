/// What the business still owes one partner (one row of `partner_balances`).
class PartnerBalance {
  /// Null for older expenses that were saved before partner ids existed.
  final String? memberId;
  final String name;
  final double owed;
  final int pendingCount;

  const PartnerBalance({required this.memberId, required this.name, required this.owed, required this.pendingCount});

  factory PartnerBalance.fromMap(Map<String, dynamic> m) {
    final owed = m['owed'];
    return PartnerBalance(
      memberId: m['member_id']?.toString(),
      name: (m['partner_name'] as String?) ?? '',
      owed: owed is num ? owed.toDouble() : (double.tryParse('$owed') ?? 0),
      pendingCount: (m['pending_count'] as num?)?.toInt() ?? 0,
    );
  }

  /// Stable key for lists and busy states.
  String get key => memberId ?? 'name:$name';
}
