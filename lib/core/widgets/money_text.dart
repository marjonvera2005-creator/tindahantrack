import 'package:flutter/material.dart';

import '../theme/app_typography.dart';
import '../utils/money.dart';

/// Shows centavos as pesos ("₱1,234.50") with fixed-width digits.
///
/// An amount is never cut off: when space is short (small phone, large
/// font) it shrinks to fit. Give it a Flexible/Expanded in a Row.
class MoneyText extends StatelessWidget {
  const MoneyText(
    this.centavos, {
    super.key,
    this.style = AppTypography.bodyStrong,
    this.color,
    this.textAlign,
  });

  final int centavos;
  final TextStyle style;
  final Color? color;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final align = switch (textAlign) {
      TextAlign.center => Alignment.center,
      TextAlign.right || TextAlign.end => Alignment.centerRight,
      _ => AlignmentDirectional.centerStart.resolve(Directionality.of(context)),
    };
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: align,
      child: Text(
        Money.format(centavos),
        style: AppTypography.numeric(style).copyWith(color: color),
        textAlign: textAlign,
        maxLines: 1,
        softWrap: false,
      ),
    );
  }
}
