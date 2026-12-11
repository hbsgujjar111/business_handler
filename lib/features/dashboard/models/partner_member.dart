/// A partner of the business (one row of `business_members`).
class PartnerMember {
  final String id;
  final String name;

  const PartnerMember({required this.id, required this.name});

  factory PartnerMember.fromMap(Map<String, dynamic> m) =>
      PartnerMember(id: m['id'].toString(), name: (m['partner_name'] as String?)?.trim() ?? '');
}
