/// Order status stored in sales.order_status. Only 'returned' changes the money totals
/// (its sale amount is reversed); 'pending' counts like 'delivered' but is listed as an open order.
class OrderStatus {
  static const pending = 'pending';
  static const delivered = 'delivered';
  static const returned = 'returned';
  static const all = [pending, delivered, returned];

  static String label(String s) {
    switch (s) {
      case pending:
        return 'Pending';
      case returned:
        return 'Returned';
      default:
        return 'Delivered';
    }
  }
}
