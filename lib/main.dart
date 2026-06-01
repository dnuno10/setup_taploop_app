import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/setup_page.dart';
import 'services/supabase_config.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: TapLoopSupabaseConfig.url,
    anonKey: TapLoopSupabaseConfig.anonKey,
  );
  runApp(const TapLoopSetupApp());
}

class TapLoopSetupApp extends StatelessWidget {
  const TapLoopSetupApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Configurar tarjetas | TapLoop',
      debugShowCheckedModeBanner: false,
      theme: tapLoopTheme(),
      home: const SetupPage(),
    );
  }
}

class MissingConfigApp extends StatelessWidget {
  const MissingConfigApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: tapLoopTheme(),
      home: Scaffold(
        body: Center(
          child: Container(
            width: 680,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: TapLoopColors.line),
              color: Colors.white,
            ),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Configuración de Supabase', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                SizedBox(height: 12),
                Text('La app ya contiene la configuración pública de Supabase integrada en lib/main.dart.'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
