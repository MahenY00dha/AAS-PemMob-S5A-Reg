import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config.dart';
import 'pages.dart';

bool get configured => supabaseUrl.startsWith('http');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (configured) {
    await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);
  }
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: const ColorScheme.dark(
        primary: Colors.white,
        onPrimary: Colors.black,
        surface: Colors.black,
        secondaryContainer: Color(0xFF2A2A2A),
        onSecondaryContainer: Colors.white,
      ),
      scaffoldBackgroundColor: Colors.black,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF161616),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(32)),
      ),
    ),
    home: !configured
        ? const Scaffold(body: Center(child: Text('Isi dulu lib/config.dart')))
        : StreamBuilder(
            stream: Supabase.instance.client.auth.onAuthStateChange,
            builder: (_, _) => Supabase.instance.client.auth.currentSession == null
                ? const LoginPage()
                : const HomePage(),
          ),
  ));
}
