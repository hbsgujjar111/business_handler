import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../utils/helpers/money_input.dart';
import '../../../utils/helpers/safe_action.dart';
import '../models/partner_share.dart';
import '../providers/profit_split_provider.dart';

/// Edit each partner's profit percentage (must add up to 100) or go back to an equal split.
class EditProfitSharesDialog extends ConsumerStatefulWidget {
  final String businessId;
  final List<PartnerShare> shares;

  const EditProfitSharesDialog({super.key, required this.businessId, required this.shares});

  @override
  ConsumerState<EditProfitSharesDialog> createState() => _EditProfitSharesDialogState();
}

class _EditProfitSharesDialogState extends ConsumerState<EditProfitSharesDialog> {
  late final List<TextEditingController> _ctrls;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _ctrls = [for (final s in widget.shares) TextEditingController(text: MoneyInput.format(s.percent))];
  }

  @override
  void dispose() {
    for (final c in _ctrls) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _send(Map<String, double> shares, String ok) async {
    setState(() => _saving = true);
    final done = await runSafely(
      () async {
        await Supabase.instance.client.rpc(
          'set_partner_shares',
          params: {'p_business_id': widget.businessId, 'p_shares': shares},
        );
        ref.invalidate(profitSplitProvider(widget.businessId));
      },
      successMessage: ok,
      failureMessage: 'Could not save the shares.',
    );
    if (!mounted) return;
    if (done) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  void _save() {
    final map = <String, double>{};
    var total = 0.0;
    for (var i = 0; i < widget.shares.length; i++) {
      final v = MoneyInput.parseAmount(_ctrls[i].text);
      if (v == null || v < 0 || v > 100) {
        runSafely(() async => throw FormatException('Enter 0 to 100 for ${widget.shares[i].name}'));
        return;
      }
      map[widget.shares[i].memberId] = v;
      total += v;
    }
    if ((total - 100).abs() > 0.001) {
      runSafely(() async => throw FormatException('Shares add up to ${MoneyInput.format(total)}, they must be 100'));
      return;
    }
    _send(map, 'Shares saved');
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Profit shares (%)'),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              for (var i = 0; i < widget.shares.length; i++)
                TextField(
                  controller: _ctrls[i],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                  decoration: InputDecoration(labelText: widget.shares[i].name, suffixText: '%'),
                ),
              const Text('Must add up to 100. Applies to every period.', style: TextStyle(fontSize: 12)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(
          onPressed: _saving ? null : () => _send({}, 'Back to equal split'),
          child: const Text('Equal split'),
        ),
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
