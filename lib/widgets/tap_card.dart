import 'package:flutter/material.dart';
import '../theme.dart';

class TapCard extends StatelessWidget {
  const TapCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
    this.selected = false,
  });

  final Widget child;
  final EdgeInsets padding;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: selected ? const Color(0xFFFFF3F0) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: selected ? TapLoopColors.ink : TapLoopColors.line,
          width: selected ? 1.6 : 1,
        ),
      ),
      child: child,
    );
  }
}
