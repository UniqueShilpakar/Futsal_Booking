import 'package:flutter/material.dart';

import 'core/network/api_client.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/home/presentation/home_screen.dart';

class FutsalBookingApp extends StatelessWidget {
  const FutsalBookingApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Futsal Booking',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF136B45),
            brightness: Brightness.light,
          ).copyWith(
            primary: const Color(0xFF136B45),
            secondary: const Color(0xFFD5F477),
            surface: const Color(0xFFFFFEFC),
          ),
          scaffoldBackgroundColor: const Color(0xFFF4F6F1),
          appBarTheme: const AppBarTheme(
            backgroundColor: Color(0xFFF4F6F1),
            foregroundColor: Color(0xFF14251D),
            centerTitle: false,
            toolbarHeight: 76,
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: const Color(0xFFFFFEFC),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Color(0xFFE1E7DF)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Color(0xFFE1E7DF)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: Color(0xFF136B45),
                width: 1.5,
              ),
            ),
          ),
          cardTheme: CardThemeData(
            color: const Color(0xFFFFFEFC),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: const BorderSide(color: Color(0xFFE5EAE2)),
            ),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            ),
          ),
          navigationBarTheme: NavigationBarThemeData(
            backgroundColor: const Color(0xFFFFFEFC),
            indicatorColor: const Color(0xFFE0F1C8),
            elevation: 0,
          ),
        ),
        home: sessionToken == null ? const LoginScreen() : const HomeScreen(),
      );
}
