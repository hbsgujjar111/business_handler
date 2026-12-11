/// Helpers for money and number text fields.
class MoneyInput {
  MoneyInput._();

  /// Parses text such as "1500", "1,500" or "1 500.50".
  /// Returns null when the text is empty or not a finite number.
  static double? parseAmount(String text) {
    final cleaned = text.trim().replaceAll(',', '').replaceAll(' ', '');
    if (cleaned.isEmpty) return null;
    final value = double.tryParse(cleaned);
    if (value == null || !value.isFinite) return null;
    return value;
  }

  /// "PKR 1500" / "PKR 99.5" for display.
  static String pkr(double value) => 'PKR ${format(value)}';

  /// Formats a number for a text field without losing decimals:
  /// 100 -> "100", 99.5 -> "99.5", 99.99 -> "99.99".
  static String format(double value) {
    var text = value.toStringAsFixed(2);
    if (text.endsWith('.00')) return text.substring(0, text.length - 3);
    if (text.endsWith('0')) text = text.substring(0, text.length - 1);
    return text;
  }
}
