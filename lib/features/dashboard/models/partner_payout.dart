double _d(Object? v) => v is num ? v.toDouble() : (double.tryParse('$v') ?? 0);

/// One row of `partner_payout_summary`: all-time profit share vs. what was already paid out.
class PartnerPayoutSummary {
  final String memberId;
  final String name;
  final double percent;
  final double share;
  final double paid;
  final double remaining;

  const PartnerPayoutSummary({
    required this.memberId,
    required this.name,
    required this.percent,
    required this.share,
    required this.paid,
    required this.remaining,
  });

  factory PartnerPayoutSummary.fromMap(Map<String, dynamic> m) => PartnerPayoutSummary(
    memberId: (m['member_id'] ?? '').toString(),
    name: (m['partner_name'] as String?) ?? '',
    percent: _d(m['share_percent']),
    share: _d(m['profit_share']),
    paid: _d(m['paid']),
    remaining: _d(m['remaining']),
  );
}

/// One row of `partner_payouts`.
class PartnerPayout {
  final String id;
  final String name;
  final double amount;
  final String note;
  final DateTime? createdAt;

  const PartnerPayout({required this.id, required this.name, required this.amount, this.note = '', this.createdAt});

  factory PartnerPayout.fromMap(Map<String, dynamic> m) => PartnerPayout(
    id: (m['id'] ?? '').toString(),
    name: (m['partner_name'] as String?) ?? '',
    amount: _d(m['amount']),
    note: (m['note'] as String?) ?? '',
    createdAt: DateTime.tryParse((m['created_at'] ?? '').toString())?.toLocal(),
  );
}
