import 'package:business_handler/features/expense/models/expense_record.dart';
import 'package:business_handler/features/sales/models/sale_record.dart';
import 'package:business_handler/utils/helpers/money_input.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SaleRecord.fromMap', () {
    test('parses a full row', () {
      final s = SaleRecord.fromMap({
        'id': 'a1',
        'toy_name': 'Car',
        'quantity': 2,
        'selling_price': 1500.5,
        'toy_cost': 1000,
        'is_toy_cost_paid': true,
        'created_at': '2026-12-01T10:00:00+00:00',
      });
      expect(s.id, 'a1');
      expect(s.quantity, 2);
      expect(s.sellingPrice, 1500.5);
      expect(s.isToyCostPaid, isTrue);
      expect(s.createdAt, isNotNull);
      expect(s.profit, 500.5);
    });

    test('missing values get safe defaults and a null paid flag means unpaid', () {
      final s = SaleRecord.fromMap({'id': 'a2', 'is_toy_cost_paid': null});
      expect(s.toyName, 'Sale');
      expect(s.quantity, 1);
      expect(s.sellingPrice, 0);
      expect(s.isToyCostPaid, isFalse);
      expect(s.createdAt, isNull);
    });
  });

  group('ExpenseRecord.fromMap', () {
    test('parses a row and tolerates missing values', () {
      final e = ExpenseRecord.fromMap({
        'id': 'e1',
        'title': 'Boxes (Packaging)',
        'amount': 250,
        'expense_type': 'Packaging',
        'paid_by': 'Ali',
        'paid_by_member_id': 'm1',
        'is_reimbursed': false,
      });
      expect(e.amount, 250);
      expect(e.paidBy, 'Ali');
      expect(e.paidByMemberId, 'm1');
      expect(e.isReimbursed, isFalse);

      final empty = ExpenseRecord.fromMap({'id': 'e2'});
      expect(empty.title, '');
      expect(empty.amount, 0);
      expect(empty.paidBy, '');
      expect(empty.paidByMemberId, isNull);
    });
  });

  test('MoneyInput.pkr', () {
    expect(MoneyInput.pkr(1500), 'PKR 1500');
    expect(MoneyInput.pkr(99.5), 'PKR 99.5');
  });
}
