import 'package:flutter/material.dart';

import '../../core/money.dart';

class AmountText extends StatelessWidget {
  const AmountText({
    super.key,
    required this.paise,
    this.color,
    this.style,
    this.forceDecimals = false,
  });

  final int paise;
  final Color? color;
  final TextStyle? style;
  final bool forceDecimals;

  @override
  Widget build(BuildContext context) {
    final base = style ?? Theme.of(context).textTheme.titleMedium;
    return Text(
      formatMoney(paise, forceDecimals: forceDecimals),
      style: base?.copyWith(color: color, fontWeight: FontWeight.w700),
    );
  }
}
