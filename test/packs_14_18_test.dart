import 'package:flutter_test/flutter_test.dart';
import 'package:business_handler/features/dashboard/models/partner_payout.dart';
import 'package:business_handler/features/dashboard/models/partner_share.dart';
import 'package:business_handler/features/dashboard/models/product_performance.dart';
import 'package:business_handler/features/dashboard/utils/report_builder.dart';
import 'package:business_handler/features/products/models/product_model.dart';
import 'package:business_handler/features/products/providers/product_provider.dart';
import 'package:business_handler/features/sales/models/order_status.dart';
import 'package:business_handler/features/sales/models/sale_record.dart';
import 'package:business_handler/features/sales/providers/sale_form_provider.dart';

void main() {
  group('SaleRecord order status', () {
    test('old rows are delivered with no customer', () {
      final s = SaleRecord.fromMap({'id': '1', 'selling_price': 100, 'toy_cost': 60});
      expect(s.orderStatus, OrderStatus.delivered);
      expect(s.customerName, '');
      expect(s.profit, 40);
    });

    test('returned order loses sale amount and other costs, keeps toy cost', () {
      final s = SaleRecord.fromMap({
        'id': '1',
        'selling_price': 2899,
        'toy_cost': 1350,
        'other_cost': 300,
        'order_status': 'returned',
      });
      expect(s.profit, -1350);
    });

    test('labels', () {
      expect(OrderStatus.label('pending'), 'Pending');
      expect(OrderStatus.label('returned'), 'Returned');
      expect(OrderStatus.label('delivered'), 'Delivered');
    });
  });

  group('validatePhone', () {
    test('accepts normal numbers and empty', () {
      expect(validatePhone(' +92 300-1234567 '), '+92 300-1234567');
      expect(validatePhone(''), '');
    });
    test('rejects letters and long values', () {
      expect(validatePhone('abc'), isNull);
      expect(validatePhone('1' * 26), isNull);
    });
  });

  group('payout models', () {
    test('summary parses numbers and strings', () {
      final s = PartnerPayoutSummary.fromMap({
        'member_id': 'm1',
        'partner_name': 'Ali',
        'share_percent': '50.00',
        'profit_share': 1074.5,
        'paid': 500,
        'remaining': '574.50',
      });
      expect(s.memberId, 'm1');
      expect(s.percent, 50);
      expect(s.remaining, 574.5);
    });

    test('payout defaults', () {
      final p = PartnerPayout.fromMap({'id': 'x', 'amount': 10});
      expect(p.note, '');
      expect(p.amount, 10);
    });
  });

  group('ProductStats', () {
    test('sums sold rows, ignores returned revenue but keeps its toy cost', () {
      final s = ProductStats.fromRows([
        {'quantity': 1, 'selling_price': 2899, 'toy_cost': 1350, 'other_cost': 300, 'order_status': 'delivered'},
        {'quantity': 2, 'selling_price': 5000, 'toy_cost': 2700, 'other_cost': 400, 'order_status': 'pending'},
        {'quantity': 1, 'selling_price': 2000, 'toy_cost': 1000, 'other_cost': 100, 'order_status': 'returned'},
      ]);
      expect(s.units, 3);
      expect(s.revenue, 7899);
      expect(s.profit, 7899 - 700 - 5050);
    });

    test('empty', () {
      final s = ProductStats.fromRows([]);
      expect(s.units, 0);
      expect(s.profit, 0);
    });
  });

  test('Product reads description', () {
    final p = Product.fromMap({'id': 'a', 'cost_price': 1, 'selling_price': 2, 'description': 'Nice toy'});
    expect(p.description, 'Nice toy');
    expect(Product.fromMap({'id': 'a', 'cost_price': 1, 'selling_price': 2}).description, '');
  });

  group('report csv', () {
    test('escapes commas and quotes', () {
      expect(csvEscape('Car, red'), '"Car, red"');
      expect(csvEscape('5" truck'), '"5"" truck"');
      expect(csvEscape('plain'), 'plain');
    });

    test('contains summary, partners and toys', () {
      final csv = buildReportCsv(
        businessName: 'Toys',
        periodLabel: 'This month',
        generatedOn: '12 Dec 2026',
        sales: 1000,
        toyCost: 600,
        otherCosts: 50,
        expenses: 100,
        profit: 250,
        shares: const [PartnerShare(name: 'Ali', percent: 50, amount: 125)],
        products: const [ProductPerformance(toyName: 'Car, red', units: 2, revenue: 1000, profit: 250)],
      );
      expect(csv, contains('Sales,1000.00'));
      expect(csv, contains('Profit,250.00'));
      expect(csv, contains('Ali,50.00,125.00'));
      expect(csv, contains('"Car, red",2,1000.00,250.00'));
    });

    test('skips empty sections', () {
      final csv = buildReportCsv(
        businessName: 'T',
        periodLabel: 'All time',
        generatedOn: 'x',
        sales: 0,
        toyCost: 0,
        otherCosts: 0,
        expenses: 0,
        profit: 0,
        shares: const [],
        products: const [],
      );
      expect(csv, isNot(contains('Partner,')));
      expect(csv, isNot(contains('Toy,Units')));
    });
  });
}
