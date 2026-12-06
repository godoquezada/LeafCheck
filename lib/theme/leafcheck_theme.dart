import 'package:material_ui/material_ui.dart';

/// Botanical Material 3 color palette for LeafCheck.
class LeafCheckColors {
  LeafCheckColors._();

  static const Color forestGreen = Color(0xFF1B4332);
  static const Color forestGreenMedium = Color(0xFF2D6A4F);
  static const Color sageGreen = Color(0xFF40916C);
  static const Color mintHighlight = Color(0xFF95D5B2);
  static const Color softLeafSurface = Color(0xFFE8F3EC);

  static const Color warmOffWhite = Color(0xFFF7F5F0);
  static const Color cardSurface = Color(0xFFFFFFFF);
  static const Color subtleBorder = Color(0xFFE2DED5);

  static const Color charcoalText = Color(0xFF1C241E);
  static const Color mutedText = Color(0xFF526056);

  static const Color edibleGreen = Color(0xFF0F6E52);
  static const Color edibleBg = Color(0xFFE1F7EF);

  static const Color toxicRed = Color(0xFFB3261E);
  static const Color toxicBg = Color(0xFFFCE8E6);

  static const Color cautionAmber = Color(0xFF8A5300);
  static const Color cautionBg = Color(0xFFFFF4E0);
}

/// Centralized Material 3 theme configuration for LeafCheck.
class LeafCheckTheme {
  LeafCheckTheme._();

  static ThemeData lightTheme() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: LeafCheckColors.forestGreen,
      brightness: Brightness.light,
      primary: LeafCheckColors.forestGreen,
      onPrimary: Colors.white,
      secondary: LeafCheckColors.sageGreen,
      onSecondary: Colors.white,
      surface: LeafCheckColors.warmOffWhite,
      onSurface: LeafCheckColors.charcoalText,
      error: LeafCheckColors.toxicRed,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: LeafCheckColors.warmOffWhite,
      appBarTheme: const AppBarTheme(
        backgroundColor: LeafCheckColors.warmOffWhite,
        foregroundColor: LeafCheckColors.charcoalText,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
      ),
      cardTheme: CardThemeData(
        color: LeafCheckColors.cardSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: LeafCheckColors.subtleBorder),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: LeafCheckColors.forestGreen,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: LeafCheckColors.forestGreen,
          side: const BorderSide(color: LeafCheckColors.forestGreen),
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: LeafCheckColors.charcoalText,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}
