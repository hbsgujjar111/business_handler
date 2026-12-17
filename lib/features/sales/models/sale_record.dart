/// One row of the `sales` table, parsed defensively (missing values get safe defaults).
class SaleRecord {
  final String id;
  final String toyName;
  final int quantity;
  final double sellingPrice;
  final double toyCost;
  final double otherCost;
  final String customerName;
  final String customerPhone;
  final String orderStatus;
  final bool isToyCostPaid;
  final DateTime? createdAt;

  const SaleRecord({
    required this.id,
    required this.toyName,
    required this.quantity,
    required this.sellingPrice,
    required this.toyCost,
    this.otherCost = 0,
    this.customerName = '',
    this.customerPhone = '',
    this.orderStatus = 'delivered',
    required this.isToyCostPaid,
    this.createdAt,
  });

  factory SaleRecord.fromMap(Map<String, dynamic> m) => SaleRecord(
    id: m['id'].toString(),
    toyName: (m['toy_name'] as String?) ?? 'Sale',
    quantity: (m['quantity'] as num?)?.toInt() ?? 1,
    sellingPrice: (m['selling_price'] as num?)?.toDouble() ?? 0,
    toyCost: (m['toy_cost'] as num?)?.toDouble() ?? 0,
    otherCost: (m['other_cost'] as num?)?.toDouble() ?? 0,
    customerName: (m['customer_name'] as String?) ?? '',
    customerPhone: (m['customer_phone'] as String?) ?? '',
    orderStatus: (m['order_status'] as String?) ?? 'delivered',
    isToyCostPaid: m['is_toy_cost_paid'] == true,
    createdAt: DateTime.tryParse((m['created_at'] ?? '').toString()),
  );

  /// A returned order loses its sale amount and other costs; the toy cost stays (edit it to 0 if the wholesaler took the toy back).
  double get profit => orderStatus == 'returned' ? -toyCost : sellingPrice - toyCost - otherCost;
}
