import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/widgets.dart';
import '../../models/referral.dart';

/// Admin editor for settings/referral. 0 turns a side's reward off.
Future<void> showReferralSettingsDialog(
  BuildContext context,
  ReferralSettings current,
) => showDialog<void>(
  context: context,
  builder: (_) => _ReferralSettingsDialog(current),
);

/// Parses a reward percent: empty means 0; otherwise 0–90. Null if invalid.
double? parseRewardPercent(String raw) {
  if (raw.trim().isEmpty) return 0;
  final v = double.tryParse(raw.trim());
  return v == null || v < 0 || v > 90 ? null : v;
}

class _ReferralSettingsDialog extends StatefulWidget {
  final ReferralSettings current;
  const _ReferralSettingsDialog(this.current);
  @override
  State<_ReferralSettingsDialog> createState() =>
      _ReferralSettingsDialogState();
}

class _ReferralSettingsDialogState extends State<_ReferralSettingsDialog> {
  late final _referee = TextEditingController(
    text: formatPercent(widget.current.refereePercent),
  );
  late final _referrer = TextEditingController(
    text: formatPercent(widget.current.referrerPercent),
  );
  bool _saving = false;

  @override
  void dispose() {
    _referee.dispose();
    _referrer.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final referee = parseRewardPercent(_referee.text);
    final referrer = parseRewardPercent(_referrer.text);
    if (referee == null || referrer == null) {
      return showToast(context, 'Enter percentages between 0 and 90');
    }
    setState(() => _saving = true);
    try {
      await FirebaseFirestore.instance
          .doc('settings/referral')
          .set(
            ReferralSettings(
              refereePercent: referee,
              referrerPercent: referrer,
            ).toMap(),
          );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showToast(context, 'Could not save: ${errorMessage(e)}');
      }
    }
  }

  Widget _field(TextEditingController c, String label, String help) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
      decoration: InputDecoration(
        labelText: label,
        helperText: help,
        suffixText: '%',
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Referral rewards'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _field(
            _referee,
            'New user discount',
            'Off their first order when they sign up with a code',
          ),
          _field(
            _referrer,
            'Referrer reward',
            "One-time discount once the friend's first order is delivered",
          ),
          Text(
            'Set 0 to turn a reward off. Changes apply to new sign-ups and '
            'deliveries; rewards already issued keep their value.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: const Text('Save'),
      ),
    ],
  );
}
