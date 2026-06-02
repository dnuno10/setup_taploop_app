import 'package:flutter/material.dart';
import '../theme.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 700;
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
                padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24, vertical: 14),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: Row(
                      children: [
                        Image.asset(
                          'assets/img/taploop_logo.png',
                          height: isMobile ? 30 : 36,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => Text(
                            'TapLoop',
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                  color: TapLoopColors.brand,
                                  fontWeight: FontWeight.w900,
                                ),
                          ),
                        ),
                        const Spacer(),
                        if (!isMobile)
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
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800, color: TapLoopColors.muted),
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
