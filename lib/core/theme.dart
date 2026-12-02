import 'package:flutter/material.dart';

/// AquaNest palette: clean white surfaces, soft tinted cards, dark ink
/// call-to-actions and a single aqua accent.
abstract final class AppColors {
  static const ink = Color(0xFF101828);
  static const inkMuted = Color(0xFF667085);
  static const accent = Color(0xFF1597A8);
  static const accentSoft = Color(0xFFE3F4F6);
  static const surface = Color(0xFFF4F6F8);
  static const border = Color(0xFFE4E7EC);
  static const danger = Color(0xFFD92D20);
  static const success = Color(0xFF12B76A);
  static const warning = Color(0xFFF79009);
}

/// Icon and tint for each product category (products have no photos yet).
typedef CategoryStyle = ({IconData icon, Color tint});

const categories = ['Purifier', 'Dispenser', 'Pump', 'Filter', 'Spare'];

CategoryStyle categoryStyle(String category) => switch (category) {
  'Purifier' => (icon: Icons.water_drop_outlined, tint: Color(0xFFE3F4F6)),
  'Dispenser' => (icon: Icons.local_drink_outlined, tint: Color(0xFFECEFFB)),
  'Pump' => (icon: Icons.plumbing, tint: Color(0xFFFFF3E3)),
  'Filter' => (icon: Icons.filter_alt_outlined, tint: Color(0xFFE8F5EC)),
  'Spare' => (icon: Icons.handyman_outlined, tint: Color(0xFFF3EDF8)),
  _ => (icon: Icons.category_outlined, tint: AppColors.surface),
};

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.accent,
    primary: AppColors.ink,
    onPrimary: Colors.white,
    secondary: AppColors.accent,
    surface: Colors.white,
    error: AppColors.danger,
  );
  const radius = BorderRadius.all(Radius.circular(16));
  const pill = StadiumBorder();

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.white,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.ink,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        color: AppColors.ink,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    ),
    textTheme: const TextTheme(
      headlineMedium: TextStyle(
        color: AppColors.ink,
        fontWeight: FontWeight.w800,
        height: 1.2,
      ),
      headlineSmall: TextStyle(
        color: AppColors.ink,
        fontSize: 24,
        fontWeight: FontWeight.w800,
        height: 1.2,
      ),
      titleLarge: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w700),
      titleMedium: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w700),
      bodyMedium: TextStyle(color: AppColors.ink),
      bodySmall: TextStyle(color: AppColors.inkMuted),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: AppColors.accent, width: 1.5),
      ),
      hintStyle: TextStyle(color: AppColors.inkMuted),
      labelStyle: TextStyle(color: AppColors.inkMuted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.ink,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 54),
        shape: pill,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        minimumSize: const Size(0, 54),
        shape: pill,
        side: const BorderSide(color: AppColors.border),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    chipTheme: const ChipThemeData(
      shape: StadiumBorder(side: BorderSide(color: AppColors.border)),
      backgroundColor: Colors.white,
      selectedColor: AppColors.ink,
      labelStyle: TextStyle(fontWeight: FontWeight.w600),
      showCheckmark: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: AppColors.accentSoft,
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.border, space: 1),
  );
}
