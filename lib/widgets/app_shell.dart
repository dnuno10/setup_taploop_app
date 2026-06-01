import 'package:flutter/material.dart';
import '../theme.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: TapLoopColors.line)),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: TapLoopColors.brand,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Center(
                            child: Text('T', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 20)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'TapLoop',
                          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                color: TapLoopColors.ink,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1.2,
                              ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: TapLoopColors.soft,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: TapLoopColors.line),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.lock_outline, size: 16, color: TapLoopColors.muted),
                              const SizedBox(width: 8),
                              Text(
                                'Configuración segura',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: TapLoopColors.muted,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}
