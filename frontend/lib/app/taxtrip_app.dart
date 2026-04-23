import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:taxtrip_app/features/auth/auth_gate.dart';

class TaxTripApp extends StatelessWidget {
  const TaxTripApp({super.key});

  // ── 브랜드 팔레트 ──────────────────────────────
  static const _coral = Color(0xFFFF6B6B); // 산호 (포인트)
  static const _sky = Color(0xFF4EC9E1); // 하늘
  static const _sand = Color(0xFFFFF8ED); // 따뜻한 배경
  static const _mint = Color(0xFF43C6AC); // 민트 (액센트)

  @override
  Widget build(BuildContext context) {
    final base = ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: _coral,
        secondary: _sky,
        tertiary: _mint,
        brightness: Brightness.light,
      ),
      useMaterial3: true,
      textTheme: GoogleFonts.notoSansKrTextTheme(),
    );

    return MaterialApp(
      title: 'TaxTrip',
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
        scaffoldBackgroundColor: _sand,

        // ── AppBar ──────────────────────────────
        appBarTheme: base.appBarTheme.copyWith(
          backgroundColor: _coral,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: false,
          titleTextStyle: GoogleFonts.notoSansKr(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
          iconTheme: const IconThemeData(color: Colors.white),
          actionsIconTheme: const IconThemeData(color: Colors.white),
        ),

        // ── Card ────────────────────────────────
        cardTheme: base.cardTheme.copyWith(
          elevation: 3,
          shadowColor: _coral.withOpacity(0.18),
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),

        // ── Input ───────────────────────────────
        inputDecorationTheme: base.inputDecorationTheme.copyWith(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(
              color: _coral.withOpacity(0.28),
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: _coral, width: 1.8),
          ),
          labelStyle: TextStyle(color: _coral.withOpacity(0.8)),
          floatingLabelStyle: const TextStyle(color: _coral),
        ),

        // ── Filled Button ────────────────────────
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: _coral,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            textStyle: GoogleFonts.notoSansKr(
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
        ),

        // ── Outlined Button ──────────────────────
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: _coral,
            side: const BorderSide(color: _coral, width: 1.5),
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            textStyle: GoogleFonts.notoSansKr(
              fontWeight: FontWeight.w600,
              fontSize: 15,
            ),
          ),
        ),

        // ── FAB ─────────────────────────────────
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: _coral,
          foregroundColor: Colors.white,
          elevation: 6,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),

        // ── Drawer ───────────────────────────────
        drawerTheme: DrawerThemeData(
          backgroundColor: Colors.white,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.only(
              topRight: Radius.circular(28),
              bottomRight: Radius.circular(28),
            ),
          ),
        ),
      ),
      home: const AuthGate(),
    );
  }
}
