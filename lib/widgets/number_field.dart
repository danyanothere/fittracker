import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../utils/ru_date.dart';

// Компактное числовое поле для веса, повторов и секунд.
class NumberField extends StatefulWidget {
  final double value;
  final String suffix;
  final bool decimal;
  final bool enabled;
  final ValueChanged<double> onChanged;

  const NumberField({
    super.key,
    required this.value,
    required this.suffix,
    this.decimal = false,
    this.enabled = true,
    required this.onChanged,
  });

  @override
  State<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<NumberField> {
  late final _ctrl = TextEditingController(text: formatWeight(widget.value));
  final _focus = FocusNode();

  static double _parse(String s) => double.tryParse(s.replaceAll(',', '.')) ?? 0;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (_focus.hasFocus) {
        _ctrl.selection = TextSelection(baseOffset: 0, extentOffset: _ctrl.text.length);
      } else {
        _ctrl.text = formatWeight(widget.value);
      }
    });
  }

  @override
  void didUpdateWidget(NumberField old) {
    super.didUpdateWidget(old);
    // значение поменяли снаружи (вес перенёсся с прошлого подхода)
    if (!_focus.hasFocus && _parse(_ctrl.text) != widget.value) {
      _ctrl.text = formatWeight(widget.value);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _ctrl,
      focusNode: _focus,
      enabled: widget.enabled,
      textAlign: TextAlign.center,
      keyboardType: TextInputType.numberWithOptions(decimal: widget.decimal),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(widget.decimal ? r'[0-9.,]' : r'[0-9]')),
        LengthLimitingTextInputFormatter(5),
      ],
      decoration: InputDecoration(
        isDense: true,
        suffixText: widget.suffix,
        fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      ),
      onChanged: (v) => widget.onChanged(_parse(v)),
    );
  }
}
