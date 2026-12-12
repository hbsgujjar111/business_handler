/// One partner's share of the period profit (one row of `partner_profit_split`).
class PartnerShare {
  final String memberId;
  final String name;
  final double percent;
  final double amount;

  const PartnerShare({this.memberId = '', required this.name, required this.percent, required this.amount});

  factory PartnerShare.fromMap(Map<String, dynamic> m) {
    double d(Object? v) => v is num ? v.toDouble() : (double.tryParse('$v') ?? 0);
    return PartnerShare(
      memberId: (m['member_id'] ?? '').toString(),
      name: (m['partner_name'] as String?) ?? '',
      percent: d(m['share_percent']),
      amount: d(m['profit_share']),
    );
  }
}
