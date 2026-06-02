import 'package:flutter/material.dart';
import '../theme.dart';

class TapCard extends StatelessWidget {
  const TapCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
    this.selected = false,
    this.highlight = false,
  });

  final Widget child;
  final EdgeInsets padding;
  final bool selected;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final color = selected || highlight ? TapLoopColors.softOrange : Colors.white;
    final borderColor = selected ? TapLoopColors.ink : (highlight ? TapLoopColors.brand.withOpacity(.28) : TapLoopColors.line);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor, width: selected ? 1.6 : 1),
      ),
      child: child,
    );
  }
}
