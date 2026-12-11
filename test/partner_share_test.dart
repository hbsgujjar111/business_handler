import 'package:business_handler/lib/features/dashboard/models/partner_share.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
