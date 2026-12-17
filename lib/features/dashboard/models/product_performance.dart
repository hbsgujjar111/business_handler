/// One row of `product_performance`: how a toy did in a period.
class ProductPerformance {
  final String toyName;
  final int units;
  final double revenue;
  final double profit;

  const ProductPerformance({required this.toyName, required this.units, required this.revenue, required this.profit});

  factory ProductPerformance.fromMap(Map<String, dynamic> m) {
    double d(Object? v) => v is num ? v.toDouble() : (double.tryParse('$v') ?? 0);
    return ProductPerformance(
      toyName: (m['toy_name'] as String?) ?? '',
      units: (m['units'] as num?)?.toInt() ?? 0,
      revenue: d(m['revenue']),
      profit: d(m['profit']),
    );
  }
}
