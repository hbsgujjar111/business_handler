import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../utils/helpers/money_input.dart';
import '../../../utils/helpers/safe_action.dart';
import '../../sales/models/order_status.dart';
import '../../sales/models/sale_record.dart';
import '../../sales/providers/sale_form_provider.dart' show validatePhone;
import '../providers/history_provider.dart';

class EditSaleDialog extends ConsumerStatefulWidget {
  final String businessId;
  final SaleRecord sale;

  const EditSaleDialog({super.key, required this.businessId, required this.sale});

  @override
  ConsumerState<EditSaleDialog> createState() => _EditSaleDialogState();
}

class _EditSaleDialogState extends ConsumerState<EditSaleDialog> {
  late final TextEditingController _qty;
  late final TextEditingController _sell;
  late final TextEditingController _cost;
  late final TextEditingController _other;
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late String _status;
  late bool _paid;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _qty = TextEditingController(text: widget.sale.quantity.toString());
    _sell = TextEditingController(text: MoneyInput.format(widget.sale.sellingPrice));
    _cost = TextEditingController(text: MoneyInput.format(widget.sale.toyCost));
    _other = TextEditingController(text: MoneyInput.format(widget.sale.otherCost));
    _name = TextEditingController(text: widget.sale.customerName);
    _phone = TextEditingController(text: widget.sale.customerPhone);
    _status = widget.sale.orderStatus;
    _paid = widget.sale.isToyCostPaid;
  }

  @override
  void dispose() {
    _qty.dispose();
    _sell.dispose();
    _cost.dispose();
    _other.dispose();
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final ok = await runSafely(
      () async {
        final qty = int.tryParse(_qty.text.trim());
        final sell = MoneyInput.parseAmount(_sell.text);
        final cost = MoneyInput.parseAmount(_cost.text);
        final other = _other.text.trim().isEmpty ? 0.0 : MoneyInput.parseAmount(_other.text);
        if (other == null || other < 0) throw const FormatException('Other costs must be 0 or more');
        final name = _name.text.trim();
        if (name.length > 80) throw const FormatException('Customer name is too long (80 characters max)');
        final phone = validatePhone(_phone.text);
        if (phone == null) throw const FormatException('Phone can only have digits, + - ( ) and spaces (25 max)');
        if (qty == null || qty < 1) throw const FormatException('Quantity must be at least 1');
        if (sell == null || sell <= 0) throw const FormatException('Enter the total sale amount (greater than 0)');
        if (cost == null || cost < 0) throw const FormatException('Enter the toy cost (0 or more)');
        await ref
            .read(historyActionsProvider)
            .updateSale(
              businessId: widget.businessId,
              id: widget.sale.id,
              quantity: qty,
              sellingPrice: sell,
              toyCost: cost,
              otherCost: other,
              customerName: name,
              customerPhone: phone,
              orderStatus: _status,
              isToyCostPaid: _paid,
            );
      },
      successMessage: 'Sale updated',
      failureMessage: 'Could not update the sale.',
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Edit sale: ${widget.sale.toyName}'),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              TextField(
                controller: _qty,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'Quantity'),
              ),
              TextField(
                controller: _sell,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                decoration: const InputDecoration(labelText: 'Total Sale (PKR)'),
              ),
              TextField(
                controller: _cost,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                decoration: const InputDecoration(labelText: 'Toy Cost - wholesale (PKR)'),
              ),
              TextField(
                controller: _other,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                decoration: const InputDecoration(labelText: 'Other costs (PKR)'),
              ),
              TextField(controller: _name, maxLength: 80, decoration: const InputDecoration(labelText: 'Customer', counterText: '')),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                maxLength: 25,
                decoration: const InputDecoration(labelText: 'Phone', counterText: ''),
              ),
              DropdownButtonFormField<String>(
                initialValue: _status,
                decoration: const InputDecoration(labelText: 'Order status'),
                items: [for (final s in OrderStatus.all) DropdownMenuItem(value: s, child: Text(OrderStatus.label(s)))],
                onChanged: _saving ? null : (v) => setState(() => _status = v ?? _status),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Toy cost paid to supplier'),
                value: _paid,
                onChanged: _saving ? null : (v) => setState(() => _paid = v),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Save'),
        ),
      ],
    );
  }
}
