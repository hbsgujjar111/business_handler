import 'package:flutter_test/flutter_test.dart';
import 'package:business_handler/features/dashboard/utils/financial_calculator.dart';
import 'package:business_handler/features/products/models/product_model.dart';
import 'package:business_handler/features/sales/models/sale_record.dart';

void main() {
  test('sale profit subtracts other costs', () {
    final s = SaleRecord.fromMap({'id': '1', 'selling_price': 2899, 'toy_cost': 1350, 'other_cost': 300});
    expect(s.profit, 1249);
  });

  test('old sales without other_cost keep their profit', () {
    final s = SaleRecord.fromMap({'id': '1', 'selling_price': 100, 'toy_cost': 60});
    expect(s.otherCost, 0);
    expect(s.profit, 40);
  });

  test('product other cost defaults to 0', () {
    final p = Product.fromMap({'id': 'a', 'cost_price': 10, 'selling_price': 20});
    expect(p.otherCost, 0);
    expect(Product.fromMap({'id': 'a', 'cost_price': 10, 'selling_price': 20, 'other_cost': 5}).otherCost, 5);
  });

  test('totals read period_other_cost', () {
    final t = FinancialTotals.fromMap({'period_other_cost': '300.5'});
    expect(t.periodOtherCost, 300.5);
  });
}
