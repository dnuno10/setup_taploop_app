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
