import 'package:flutter_test/flutter_test.dart';
import 'package:business_handler/features/dashboard/models/partner_share.dart';

void main() {
  test('parses numbers and strings', () {
    final s = PartnerShare.fromMap({'partner_name': 'Ali', 'share_percent': '50.00', 'profit_share': 1250.5});
    expect(s.name, 'Ali');
    expect(s.percent, 50);
    expect(s.amount, 1250.5);
  });

  test('missing values become zero', () {
    final s = PartnerShare.fromMap({});
    expect(s.name, '');
    expect(s.amount, 0);
  });

  test('keeps the member id', () {
    final s = PartnerShare.fromMap({'member_id': 'abc', 'partner_name': 'Ali'});
    expect(s.memberId, 'abc');
  });
}
