import 'package:fl_clash/common/campus_history.dart';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/features/form/form.dart';
import 'package:fl_clash/providers/campus_usage.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class CampusLimitsForm extends ConsumerStatefulWidget {
  const CampusLimitsForm(this.limits, {super.key});

  final CampusLimits limits;

  @override
  ConsumerState<CampusLimitsForm> createState() => _CampusLimitsFormState();
}

class _CampusLimitsFormState extends ConsumerState<CampusLimitsForm> {
  late String _quota = widget.limits.quotaMB?.toString() ?? '';
  late String _warning = widget.limits.warningMB?.toString() ?? '';
  late String _balance = widget.limits.lowBalanceFen == null
      ? ''
      : (widget.limits.lowBalanceFen! / 100).toStringAsFixed(2);
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    if (_saving) return;
    final labels = context.appLocalizations;
    int? megabytes(String value) =>
        RegExp(r'^\d+$').hasMatch(value) ? int.tryParse(value) : null;
    final quota = megabytes(_quota);
    final warning = megabytes(_warning);
    final balance = double.tryParse(_balance.replaceAll(',', '.'));
    if ((_quota.isNotEmpty && (quota == null || quota <= 0)) ||
        (_warning.isNotEmpty && (warning == null || warning <= 0)) ||
        (warning != null && quota != null && warning > quota) ||
        (_balance.isNotEmpty &&
            (balance == null ||
                !RegExp(r'^\d{1,7}([.,]\d{1,2})?$').hasMatch(_balance)))) {
      setState(() => _error = labels.ustbInvalid);
      return;
    }
    setState(() => _saving = true);
    var saved = false;
    try {
      saved = await CampusLimits(
        quotaMB: quota,
        warningMB: warning,
        lowBalanceFen: balance == null ? null : (balance * 100).round(),
      ).save();
    } on Exception {
      saved = false;
    }
    if (!mounted) return;
    if (saved) {
      ref.invalidate(campusLimitsProvider);
      Navigator.of(context).pop();
    } else {
      setState(() {
        _saving = false;
        _error = labels.cannotSave;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final labels = context.appLocalizations;
    Widget field(
      String label,
      String initial,
      ValueChanged<String> onChanged, {
      bool money = false,
    }) => FormRow(
      title: label,
      trailing: FormRowTextField(
        initialValue: initial,
        hintText: labels.disabled,
        keyboardType: TextInputType.numberWithOptions(decimal: money),
        autocorrect: false,
        inputFormatters: [LengthLimitingTextInputFormatter(10)],
        onChanged: onChanged,
      ),
    );
    return FormPage(
      title: labels.ustbAlerts,
      saving: _saving,
      onSave: _save,
      error: _error,
      children: [
        AbsorbPointer(
          absorbing: _saving,
          child: generateSection(
            footer: labels.ustbAlertTip,
            items: [
              field(labels.ustbQuota, _quota, (value) => _quota = value),
              field(
                labels.ustbThreshold,
                _warning,
                (value) => _warning = value,
              ),
              field(
                labels.ustbMinimum,
                _balance,
                (value) => _balance = value,
                money: true,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
