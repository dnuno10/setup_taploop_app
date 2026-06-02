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
                border: Border(bottom: BorderSide(color: TapLoopColors.line))),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.symmetric(
                    horizontal: isMobile ? 18 : 28, vertical: 14),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 980),
                    child: Row(
                      children: [
                        Image.asset(
                          'assets/img/taploop_logo.jpg',
                          height: isMobile ? 34 : 40,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => Text('TapLoop',
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineMedium
                                  ?.copyWith(
                                      color: TapLoopColors.brand,
                                      fontWeight: FontWeight.w900)),
                        ),
                        const Spacer(),
                        if (!isMobile)
                          Text('Configuración segura',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: TapLoopColors.muted)),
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
