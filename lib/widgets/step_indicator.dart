import 'package:flutter/material.dart';
import '../theme.dart';

class StepIndicator extends StatelessWidget {
  const StepIndicator({super.key, required this.currentStep, required this.steps, required this.onStepTap});

  final int currentStep;
  final List<String> steps;
  final ValueChanged<int> onStepTap;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < steps.length; i++)
          InkWell(
            onTap: i <= currentStep ? () => onStepTap(i) : null,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              decoration: BoxDecoration(
                color: i == currentStep ? TapLoopColors.ink : Colors.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: i <= currentStep ? TapLoopColors.ink.withOpacity(.18) : TapLoopColors.line),
              ),
              child: Text(
                '${i + 1}. ${steps[i]}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: i == currentStep ? Colors.white : TapLoopColors.muted,
                      fontWeight: FontWeight.w900,
                    ),
              ),
            ),
          ),
      ],
    );
  }
}
