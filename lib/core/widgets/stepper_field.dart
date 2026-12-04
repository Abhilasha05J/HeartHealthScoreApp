import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:heart_health_score/core/theme/app_colors.dart';
import 'package:heart_health_score/core/theme/app_text_styles.dart';

/// Numeric field that can be typed into directly or nudged with the
/// up/down chevrons. Always reports an in-range value to [onChanged]
/// (typed values are clamped to [min]..[max]); the text is normalised
/// on blur / submit.
class StepperField extends StatefulWidget {
  const StepperField({
    super.key,
    required this.label,
    required this.value,
    required this.unit,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final String unit;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  State<StepperField> createState() => _StepperFieldState();
}

class _StepperFieldState extends State<StepperField> {
  late final TextEditingController _controller;
  late final FocusNode _focus;
  late int _lastEmitted;
  bool _outOfRange = false;

  @override
  void initState() {
    super.initState();
    _lastEmitted = widget.value;
    _controller = TextEditingController(text: '${widget.value}');
    _focus = FocusNode()..addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant StepperField old) {
    super.didUpdateWidget(old);
    // External change (not caused by our own typing) -> sync the text.
    if (widget.value != old.value && widget.value != _lastEmitted) {
      _lastEmitted = widget.value;
      _setText(widget.value);
    }
  }

  @override
  void dispose() {
    _focus
      ..removeListener(_onFocusChange)
      ..dispose();
    _controller.dispose();
    super.dispose();
  }

  int _clamp(int v) => v.clamp(widget.min, widget.max).toInt();

  void _setText(int v) {
    final s = '$v';
    _controller.value = TextEditingValue(
      text: s,
      selection: TextSelection.collapsed(offset: s.length),
    );
  }

  void _emit(int v) {
    _lastEmitted = v;
    widget.onChanged(v);
  }

  void _onFocusChange() {
    if (!_focus.hasFocus) _commit();
  }

  /// Normalise whatever is typed: empty -> last valid, out of range -> clamped.
  void _commit() {
    final parsed = int.tryParse(_controller.text);
    final v = _clamp(parsed ?? _lastEmitted);
    _setText(v);
    //_emit(v);
    if (_outOfRange) setState(() => _outOfRange = false);
  }

  void _onTextChanged(String s) {
    final parsed = int.tryParse(s);
    if (parsed == null) {
      if (_outOfRange) setState(() => _outOfRange = false);
      return; // empty while typing; restored on blur
    }
    final bad = parsed < widget.min || parsed > widget.max;
    if (bad != _outOfRange) setState(() => _outOfRange = bad);
    _emit(_clamp(parsed));
  }

  void _step(int delta) {
    final current = int.tryParse(_controller.text) ?? _lastEmitted;
    final next = _clamp(current + delta);
    _setText(next);
    _emit(next);
    if (_outOfRange) setState(() => _outOfRange = false);
  }

  @override
  Widget build(BuildContext context) {
    final borderColor = _outOfRange ? AppColors.errorColor : AppColors.divider;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.label,
          style: AppTextStyles.hint,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
          //  color: AppColors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  focusNode: _focus,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(3),
                  ],
                  style: AppTextStyles.statValue.copyWith(
                    color: AppColors.inputText,
                    fontSize: 20,
                  ),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding:
                    EdgeInsets.symmetric(horizontal: 8, vertical: 14),
                  ),
                  onChanged: _onTextChanged,
                  onSubmitted: (_) => _commit(),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _Chevron(
                    icon: Icons.keyboard_arrow_up_rounded,
                    semanticLabel: 'Increase ${widget.label}',
                    onTap: () => _step(1),
                  ),
                  _Chevron(
                    icon: Icons.keyboard_arrow_down_rounded,
                    semanticLabel: 'Decrease ${widget.label}',
                    onTap: () => _step(-1),
                  ),
                ],
              ),
              const SizedBox(width: 4),
            ],
          ),
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            _outOfRange
                ? '${widget.min}–${widget.max} ${widget.unit}'
                : widget.unit,
            style: AppTextStyles.hint.copyWith(
              color: _outOfRange ? AppColors.errorColor : null,
            ),
          ),
        ),
      ],
    );
  }
}

class _Chevron extends StatelessWidget {
  const _Chevron({
    required this.icon,
    required this.onTap,
    required this.semanticLabel,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 36,
          height: 24,
          child: Icon(icon, size: 22, color: AppColors.accentColor),
        ),
      ),
    );
  }
}