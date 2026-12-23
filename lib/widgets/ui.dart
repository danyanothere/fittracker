import 'dart:async';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/services.dart';
import '../theme.dart';
import '../utils/ru_date.dart';

// Появление блока: лёгкий подъём с проявлением, каждый следующий чуть позже.
class Appear extends StatelessWidget {
  final int order;
  final Widget child;
  const Appear({super.key, this.order = 0, required this.child});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final delay = order * 50;
    final total = 240 + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 12 * (1 - t)), child: child),
      ),
      child: child,
    );
  }
}

// Карточка слегка сжимается под пальцем.
class Pressable extends StatefulWidget {
  final VoidCallback? onTap;
  final Widget child;
  const Pressable({super.key, required this.onTap, required this.child});

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        child: AnimatedScale(
          scale: _down && !MediaQuery.disableAnimationsOf(context) ? 0.96 : 1,
          duration: const Duration(milliseconds: 120),
          child: widget.child,
        ),
      ),
    );
  }
}

// Большая плитка выбора вместо мелких кнопок-таблеток.
class ChoiceTile extends StatelessWidget {
  final IconData? icon;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;
  const ChoiceTile({
    super.key,
    this.icon,
    required this.title,
    this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: Pressable(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            color: selected ? context.c.high : context.c.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: selected ? context.c.accent : Colors.transparent, width: 2),
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, color: selected ? context.c.accent : context.c.muted),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: Theme.of(context).textTheme.titleMedium),
                    if (subtitle != null)
                      Text(subtitle!,
                          style: TextStyle(
                              fontSize: 15, color: context.c.muted)),
                  ],
                ),
              ),
              if (selected) Icon(LucideIcons.circleCheck, color: context.c.accent),
            ],
          ),
        ),
      ),
    );
  }
}

// Маленькая плитка, когда вариантов много.
class ChoicePill extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool selected;
  final VoidCallback onTap;
  const ChoicePill({
    super.key,
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        child: Pressable(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: selected ? context.c.high : context.c.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: selected ? context.c.accent : Colors.transparent, width: 2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 22, color: selected ? context.c.accent : context.c.muted),
                const SizedBox(width: 10),
                Text(title, style: Theme.of(context).textTheme.titleSmall),
              ],
            ),
          ),
        ),
      );
}

// Крупное число с кнопками минус и плюс. Удержание кнопки листает быстрее,
// тап по числу открывает ввод с клавиатуры.
class BigStepper extends StatelessWidget {
  final double value;
  final double step;
  final double min;
  final double max;
  final String unit;
  final bool decimal;
  final double size;
  final ValueChanged<double> onChanged;

  const BigStepper({
    super.key,
    required this.value,
    required this.step,
    this.min = 0,
    this.max = 999,
    required this.unit,
    this.decimal = false,
    this.size = 72,
    required this.onChanged,
  });

  void _shift(double by) => onChanged((value + by).clamp(min, max));

  Future<void> _type(BuildContext context) async {
    final ctrl = TextEditingController(text: formatWeight(value));
    ctrl.selection = TextSelection(baseOffset: 0, extentOffset: ctrl.text.length);
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(unit),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.numberWithOptions(decimal: decimal),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(decimal ? r'[0-9.,]' : r'[0-9]')),
            LengthLimitingTextInputFormatter(5),
          ],
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
          TextButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Готово')),
        ],
      ),
    );
    final parsed = double.tryParse((text ?? '').replaceAll(',', '.'));
    if (parsed != null) onChanged(parsed.clamp(min, max));
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _HoldButton(icon: LucideIcons.minus, label: 'Меньше: $unit', onStep: () => _shift(-step)),
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => _type(context),
            child: Column(
              children: [
                FittedBox(
                  child: Text(formatWeight(value),
                      style: TextStyle(
                          fontFamily: displayFont,
                          fontSize: size,
                          fontWeight: FontWeight.w800,
                          height: 1)),
                ),
                Text(unit, style: TextStyle(color: context.c.muted, fontSize: 15)),
              ],
            ),
          ),
        ),
        _HoldButton(icon: LucideIcons.plus, label: 'Больше: $unit', onStep: () => _shift(step)),
      ],
    );
  }
}

class _HoldButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final VoidCallback onStep;
  const _HoldButton({required this.icon, required this.label, required this.onStep});

  @override
  State<_HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<_HoldButton> {
  Timer? _timer;

  void _step() {
    HapticFeedback.selectionClick();
    widget.onStep(); // widget свежий на каждом тике: значение растёт от текущего
  }

  void _stop() => _timer?.cancel();

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPressStart: (_) =>
          _timer = Timer.periodic(const Duration(milliseconds: 90), (_) => _step()),
      onLongPressEnd: (_) => _stop(),
      onLongPressCancel: _stop,
      child: Semantics(
        label: widget.label,
        child: IconButton.filled(
        style: IconButton.styleFrom(
          backgroundColor: context.c.high,
          foregroundColor: context.c.text,
          fixedSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        onPressed: _step,
        icon: Icon(widget.icon, size: 24),
        ),
      ),
    );
  }
}
