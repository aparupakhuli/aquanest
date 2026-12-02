import 'package:flutter/material.dart';

/// Brand colours that read well on both light and dark backgrounds.
/// Anything that must flip between modes lives in [AppPalette] instead.
abstract final class AppColors {
  static const accent = Color(0xFF1597A8);
  static const danger = Color(0xFFD92D20);
  static const success = Color(0xFF12B76A);
  static const warning = Color(0xFFF79009);
}

/// Mode-dependent colours. Read with `context.palette`.
///
/// Light: white surfaces, soft tinted cards and dark "ink" call-to-actions.
/// Dark: near-black surfaces with light ink, so primary buttons invert.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final Color ink; // main text and primary buttons
  final Color inkMuted; // secondary text
  final Color onInk; // text/icons on an ink background
  final Color background; // scaffold
  final Color card; // sheets, cards, nav bar
  final Color surface; // inputs, subtle fills
  final Color border;
  final Color accentSoft; // selected / highlighted fills
  final List<Color> categoryTints; // in [categories] order, then fallback

  const AppPalette({
    required this.ink,
    required this.inkMuted,
    required this.onInk,
    required this.background,
    required this.card,
    required this.surface,
    required this.border,
    required this.accentSoft,
    required this.categoryTints,
  });

  static const light = AppPalette(
    ink: Color(0xFF101828),
    inkMuted: Color(0xFF667085),
    onInk: Colors.white,
    background: Colors.white,
    card: Colors.white,
    surface: Color(0xFFF4F6F8),
    border: Color(0xFFE4E7EC),
    accentSoft: Color(0xFFE3F4F6),
    categoryTints: [
      Color(0xFFE3F4F6), // Purifier
      Color(0xFFECEFFB), // Dispenser
      Color(0xFFFFF3E3), // Pump
      Color(0xFFE8F5EC), // Filter
      Color(0xFFF3EDF8), // Spare
      Color(0xFFF4F6F8), // other
    ],
  );

  static const dark = AppPalette(
    ink: Color(0xFFF5F5F6),
    inkMuted: Color(0xFF98A2B3),
    onInk: Color(0xFF0C111D),
    background: Color(0xFF0C111D),
    card: Color(0xFF161B26),
    surface: Color(0xFF1F242F),
    border: Color(0xFF333741),
    accentSoft: Color(0xFF0E3A40),
    categoryTints: [
      Color(0xFF12343A),
      Color(0xFF1E2440),
      Color(0xFF3A2C17),
      Color(0xFF173322),
      Color(0xFF2C2238),
      Color(0xFF1F242F),
    ],
  );

  Color tintFor(String category) {
    final i = categories.indexOf(category);
    return categoryTints[i < 0 ? categories.length : i];
  }

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      ink: l(ink, other.ink),
      inkMuted: l(inkMuted, other.inkMuted),
      onInk: l(onInk, other.onInk),
      background: l(background, other.background),
      card: l(card, other.card),
      surface: l(surface, other.surface),
      border: l(border, other.border),
      accentSoft: l(accentSoft, other.accentSoft),
      categoryTints: [
        for (var i = 0; i < categoryTints.length; i++)
          l(categoryTints[i], other.categoryTints[i]),
      ],
    );
  }
}

extension PaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}

const categories = ['Purifier', 'Dispenser', 'Pump', 'Filter', 'Spare'];

/// Icon for each product category (shown when a product has no photo).
IconData categoryIcon(String category) => switch (category) {
  'Purifier' => Icons.water_drop_outlined,
  'Dispenser' => Icons.local_drink_outlined,
  'Pump' => Icons.plumbing,
  'Filter' => Icons.filter_alt_outlined,
  'Spare' => Icons.handyman_outlined,
  _ => Icons.category_outlined,
};

/// Shared motion values so animations feel consistent.
abstract final class Motion {
  static const fast = Duration(milliseconds: 180);
  static const medium = Duration(milliseconds: 320);
  static const curve = Curves.easeOutCubic;

  /// Respects the OS "remove animations" accessibility setting.
  static Duration of(BuildContext context, Duration d) =>
      MediaQuery.maybeDisableAnimationsOf(context) == true ? Duration.zero : d;
}

ThemeData buildAppTheme([Brightness brightness = Brightness.light]) {
  final p = brightness == Brightness.dark ? AppPalette.dark : AppPalette.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.accent,
    brightness: brightness,
    primary: p.ink,
    onPrimary: p.onInk,
    secondary: AppColors.accent,
    surface: p.card,
    onSurface: p.ink,
    error: AppColors.danger,
  );
  const radius = BorderRadius.all(Radius.circular(16));
  const pill = StadiumBorder();

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    extensions: [p],
    scaffoldBackgroundColor: p.background,
    canvasColor: p.background,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
      },
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: p.background,
      surfaceTintColor: Colors.transparent,
      foregroundColor: p.ink,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      centerTitle: true,
      titleTextStyle: TextStyle(
        color: p.ink,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    ),
    textTheme: TextTheme(
      headlineMedium: TextStyle(
        color: p.ink,
        fontWeight: FontWeight.w800,
        height: 1.2,
      ),
      headlineSmall: TextStyle(
        color: p.ink,
        fontSize: 24,
        fontWeight: FontWeight.w800,
        height: 1.2,
      ),
      titleLarge: TextStyle(color: p.ink, fontWeight: FontWeight.w700),
      titleMedium: TextStyle(color: p.ink, fontWeight: FontWeight.w700),
      bodyLarge: TextStyle(color: p.ink),
      bodyMedium: TextStyle(color: p.ink),
      bodySmall: TextStyle(color: p.inkMuted),
    ),
    iconTheme: IconThemeData(color: p.ink),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: const OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide.none,
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide.none,
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: AppColors.accent, width: 1.5),
      ),
      hintStyle: TextStyle(color: p.inkMuted),
      labelStyle: TextStyle(color: p.inkMuted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.ink,
        foregroundColor: p.onInk,
        disabledBackgroundColor: p.border,
        disabledForegroundColor: p.inkMuted,
        minimumSize: const Size(0, 54),
        shape: pill,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.ink,
        minimumSize: const Size(0, 54),
        shape: pill,
        side: BorderSide(color: p.border),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: AppColors.accent),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: p.ink,
        selectedForegroundColor: p.onInk,
        foregroundColor: p.ink,
        side: BorderSide(color: p.border),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: StadiumBorder(side: BorderSide(color: p.border)),
      backgroundColor: p.card,
      selectedColor: p.ink,
      labelStyle: const TextStyle(fontWeight: FontWeight.w600),
      showCheckmark: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: p.accentSoft,
      height: 68,
      elevation: 0,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected)
              ? AppColors.accent
              : p.inkMuted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: s.contains(WidgetState.selected) ? p.ink : p.inkMuted,
        ),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.card,
      surfaceTintColor: Colors.transparent,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.ink,
      contentTextStyle: TextStyle(color: p.onInk),
      shape: const RoundedRectangleBorder(borderRadius: radius),
    ),
    dividerTheme: DividerThemeData(color: p.border, space: 1),
  );
}
