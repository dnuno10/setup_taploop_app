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
      spacing: 10,
      runSpacing: 10,
      children: [
        for (var i = 0; i < steps.length; i++)
          InkWell(
            onTap: i <= currentStep ? () => onStepTap(i) : null,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: i == currentStep ? TapLoopColors.ink : TapLoopColors.soft,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: i == currentStep ? TapLoopColors.ink : TapLoopColors.line),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 11,
                    backgroundColor: i == currentStep ? TapLoopColors.brand : Colors.white,
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: i == currentStep ? Colors.white : TapLoopColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    steps[i],
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: i == currentStep ? Colors.white : TapLoopColors.muted,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
