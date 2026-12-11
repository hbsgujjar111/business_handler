import 'package:business_handler/features/dashboard/models/partner_member.dart';
import 'package:business_handler/features/dashboard/models/stats_period.dart';
import 'package:business_handler/features/dashboard/utils/financial_calculator.dart';
import 'package:business_handler/features/expense/models/partner_balance.dart';
import 'package:business_handler/features/expense/utils/payer_option.dart';
import 'package:flutter_test/flutter_test.dart';

// The money maths now runs in SQL (public.business_totals, fix_pack_4.sql) and was tested there.
// These tests cover the Dart side: parsing, periods and payer choices.
void main() {
  group('FinancialTotals.fromMap', () {
    test('parses numbers and numeric strings, and treats missing values as 0', () {
      final t = FinancialTotals.fromMap({
        'wallet_cash': 1400,
        'pending_toy_cost': '600.5',
        'pending_reimbursements': 200.0,
        'period_sales': 1000,
        'period_toy_cost': null,
        'period_expenses': 'abc',
        // period_profit missing
      });
      expect(t.walletCash, 1400);
      expect(t.pendingToyCost, 600.5);
      expect(t.pendingReimbursements, 200);
      expect(t.periodSales, 1000);
      expect(t.periodToyCost, 0);
      expect(t.periodExpenses, 0);
      expect(t.periodProfit, 0);
    });
  });

  group('StatsPeriod.range', () {
    final now = DateTime(2026, 12, 9, 15, 30);

    test('this month is [1 Dec, 1 Jan)', () {
      final r = StatsPeriod.thisMonth.range(now);
      expect(r.from, DateTime(2026, 12, 1));
      expect(r.to, DateTime(2027, 1, 1));
    });

    test('last month is [1 Nov, 1 Dec)', () {
      final r = StatsPeriod.lastMonth.range(now);
      expect(r.from, DateTime(2026, 11, 1));
      expect(r.to, DateTime(2026, 12, 1));
    });

    test('last month in January goes back to December of the previous year', () {
      final r = StatsPeriod.lastMonth.range(DateTime(2027, 1, 15));
      expect(r.from, DateTime(2026, 12, 1));
      expect(r.to, DateTime(2027, 1, 1));
    });

    test('all time has no limits', () {
      final r = StatsPeriod.allTime.range(now);
      expect(r.from, isNull);
      expect(r.to, isNull);
    });

    test('custom range includes both end days', () {
      final r = StatsPeriod.custom.range(now, custom: (start: DateTime(2026, 12, 30), end: DateTime(2026, 12, 31)));
      expect(r.from, DateTime(2026, 12, 30));
      expect(r.to, DateTime(2027, 1, 1));
    });

    test('custom without a picked range has no limits', () {
      final r = StatsPeriod.custom.range(now);
      expect(r.from, isNull);
      expect(r.to, isNull);
    });
  });

  group('PayerOption', () {
    const ali = PartnerMember(id: 'm1', name: 'Ali');
    const sara = PartnerMember(id: 'm2', name: 'Sara');

    test('build lists the wallet first, then partners', () {
      final o = PayerOption.build([ali, sara]);
      expect(o.map((e) => e.key), ['wallet', 'm1', 'm2']);
      expect(o[1].paidBy, 'Ali');
      expect(o[1].memberId, 'm1');
      expect(o.first.isWallet, isTrue);
      expect(o.first.memberId, isNull);
    });

    test('an old payer name that is not a partner gets its own entry', () {
      final o = PayerOption.build([ali], legacyName: 'Zed');
      expect(o.last.key, 'legacy:Zed');
      expect(o.last.paidBy, 'Zed');
      expect(o.last.memberId, isNull);
      // a name that matches a partner, or the wallet, adds nothing
      expect(PayerOption.build([ali], legacyName: 'Ali').length, 2);
      expect(PayerOption.build([ali], legacyName: FinancialCalculator.walletPayer).length, 2);
    });

    test('forExpense matches by id first, then by name, else the wallet', () {
      final o = PayerOption.build([ali, sara]);
      expect(PayerOption.forExpense(o, paidBy: 'Old Name', memberId: 'm2').key, 'm2');
      expect(PayerOption.forExpense(o, paidBy: 'Ali').key, 'm1');
      expect(PayerOption.forExpense(o, paidBy: 'Nobody').key, 'wallet');
      expect(PayerOption.forExpense(o, paidBy: FinancialCalculator.walletPayer).key, 'wallet');
    });
  });

  group('PartnerBalance.fromMap', () {
    test('parses a row with a partner id', () {
      final b = PartnerBalance.fromMap({'member_id': 'm1', 'partner_name': 'Ali', 'owed': 200, 'pending_count': 2});
      expect(b.memberId, 'm1');
      expect(b.owed, 200);
      expect(b.pendingCount, 2);
      expect(b.key, 'm1');
    });

    test('older expenses without a partner id are keyed by name', () {
      final b = PartnerBalance.fromMap({'member_id': null, 'partner_name': 'Zed', 'owed': '75.5', 'pending_count': 1});
      expect(b.memberId, isNull);
      expect(b.owed, 75.5);
      expect(b.key, 'name:Zed');
    });
  });
}
