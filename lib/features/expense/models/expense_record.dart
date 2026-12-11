/// One row of the `expenses` table, parsed defensively (missing values get safe defaults).
class ExpenseRecord {
  final String id;
  final String title;
  final double amount;
  final String expenseType;
  final String paidBy;

  /// Null for wallet expenses and for old expenses saved before partner ids existed.
  final String? paidByMemberId;
  final bool isReimbursed;
  final DateTime? createdAt;

  const ExpenseRecord({
    required this.id,
    required this.title,
    required this.amount,
    required this.expenseType,
    required this.paidBy,
    this.paidByMemberId,
    required this.isReimbursed,
    this.createdAt,
  });

  factory ExpenseRecord.fromMap(Map<String, dynamic> m) => ExpenseRecord(
    id: m['id'].toString(),
    title: (m['title'] as String?) ?? '',
    amount: (m['amount'] as num?)?.toDouble() ?? 0,
    expenseType: (m['expense_type'] as String?) ?? '',
    paidBy: (m['paid_by'] as String?) ?? '',
    paidByMemberId: m['paid_by_member_id']?.toString(),
    isReimbursed: m['is_reimbursed'] == true,
    createdAt: DateTime.tryParse((m['created_at'] ?? '').toString()),
  );
}
