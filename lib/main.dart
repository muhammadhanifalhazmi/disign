import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_fonts/google_fonts.dart';
import 'firebase_options.dart';
import 'screens/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const DisignApp());
}

class DisignApp extends StatelessWidget {
  const DisignApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Disign',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: MaterialColor(0xFF39638D, {
          50: const Color(0xFFE8EDF4),
          100: const Color(0xFFC5D2E3),
          200: const Color(0xFF9FB4D1),
          300: const Color(0xFF7896BF),
          400: const Color(0xFF5C80B1),
          500: const Color(0xFF39638D),
          600: const Color(0xFF335B85),
          700: const Color(0xFF2C517A),
          800: const Color(0xFF254770),
          900: const Color(0xFF193657),
        }),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF39638D),
          brightness: Brightness.light,
        ),
        textTheme: GoogleFonts.robotoTextTheme(
          Theme.of(context).textTheme,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF39638D),
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF39638D),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFF39638D), width: 2),
          ),
        ),
        iconTheme: const IconThemeData(
          color: Color(0xFF39638D),
          size: 24,
        ),
        primaryIconTheme: const IconThemeData(
          color: Colors.white,
          size: 24,
        ),
      ),
      home: const SplashScreen(),
    );
  }
}
