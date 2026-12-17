import '../models/partner_share.dart';
import '../models/product_performance.dart';

String csvEscape(String v) => v.contains(RegExp(r'[",\n\r]')) ? '"${v.replaceAll('"', '""')}"' : v;

String _n(double v) => v.toStringAsFixed(2);

/// Plain CSV text of a period report (paste into Google Sheets, Excel or WhatsApp).
String buildReportCsv({
  required String businessName,
  required String periodLabel,
  required String generatedOn,
  required double sales,
  required double toyCost,
  required double otherCosts,
  required double expenses,
  required double profit,
  required List<PartnerShare> shares,
  required List<ProductPerformance> products,
}) {
  final b = StringBuffer()
    ..writeln('${csvEscape(businessName)} - ${csvEscape(periodLabel)}')
    ..writeln('Generated,${csvEscape(generatedOn)}')
    ..writeln()
    ..writeln('Summary,PKR')
    ..writeln('Sales,${_n(sales)}')
    ..writeln('Toy cost,${_n(toyCost)}')
    ..writeln('Other costs,${_n(otherCosts)}')
    ..writeln('Expenses,${_n(expenses)}')
    ..writeln('Profit,${_n(profit)}');
  if (shares.isNotEmpty) {
    b
      ..writeln()
      ..writeln('Partner,Share %,Profit share');
    for (final s in shares) {
      b.writeln('${csvEscape(s.name)},${_n(s.percent)},${_n(s.amount)}');
    }
  }
  if (products.isNotEmpty) {
    b
      ..writeln()
      ..writeln('Toy,Units,Revenue,Profit');
    for (final p in products) {
      b.writeln('${csvEscape(p.toyName)},${p.units},${_n(p.revenue)},${_n(p.profit)}');
    }
  }
  return b.toString();
}
