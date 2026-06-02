import 'package:flutter/material.dart';
import '../theme.dart';

class TapCard extends StatelessWidget {
  const TapCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(22),
    this.selected = false,
    this.highlight = false,
  });

  final Widget child;
  final EdgeInsets padding;
  final bool selected;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: selected || highlight ? TapLoopColors.softOrange : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selected ? TapLoopColors.brand.withOpacity(.42) : TapLoopColors.line,
          width: selected ? 1.4 : 1,
        ),
      ),
      child: child,
    );
  }
}
