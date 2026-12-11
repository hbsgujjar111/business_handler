import '../../dashboard/models/partner_member.dart';
import '../../dashboard/utils/financial_calculator.dart';

/// One choice in a "Paid By" dropdown: the business wallet, a partner, or (when editing
/// an old expense) a name that is no longer a partner.
class PayerOption {
  // ignore: unintended_html_in_doc_comment
  /// Dropdown value: 'wallet', a partner id, or 'legacy:<name>'.
  final String key;
  final String label;

  /// Value stored in `expenses.paid_by`.
  final String paidBy;

  /// Value stored in `expenses.paid_by_member_id` (null for wallet and legacy names).
  final String? memberId;

  const PayerOption({required this.key, required this.label, required this.paidBy, this.memberId});

  static const PayerOption wallet = PayerOption(
    key: 'wallet',
    label: FinancialCalculator.walletPayer,
    paidBy: FinancialCalculator.walletPayer,
  );

  bool get isWallet => key == 'wallet';

  /// Wallet first, then each partner. [legacyName] adds an extra entry for an old
  /// expense whose payer name matches no current partner.
  static List<PayerOption> build(List<PartnerMember> members, {String? legacyName}) {
    final options = <PayerOption>[
      wallet,
      for (final m in members) PayerOption(key: m.id, label: m.name, paidBy: m.name, memberId: m.id),
    ];
    final name = legacyName?.trim() ?? '';
    if (name.isNotEmpty && name != FinancialCalculator.walletPayer && !members.any((m) => m.name == name)) {
      options.add(PayerOption(key: 'legacy:$name', label: '$name (not a partner)', paidBy: name));
    }
    return options;
  }

  /// The option that matches an existing expense (by partner id first, then by name).
  static PayerOption forExpense(List<PayerOption> options, {required String paidBy, String? memberId}) {
    if (paidBy == FinancialCalculator.walletPayer) return wallet;
    if (memberId != null) {
      for (final o in options) {
        if (o.memberId == memberId) return o;
      }
    }
    for (final o in options) {
      if (!o.isWallet && o.paidBy == paidBy) return o;
    }
    return wallet;
  }
}
