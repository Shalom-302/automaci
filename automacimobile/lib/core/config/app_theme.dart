import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Palette AutomaCI.
///
/// Une couleur principale franche pour les actions (texte blanc lisible
/// dessus), un accent lumineux, des surfaces blanches. AgentSys remplace ces
/// valeurs par l'identité du cahier des charges : on change les couleurs ICI,
/// jamais en dur dans un écran.
class AppColors {
  const AppColors._();

  static const Color primary = Color(0xFF121C2D);
  static const Color primaryDark = Color(0xFF0A111D);
  static const Color accent = Color(0xFFC86419);
  static const Color accentLight = Color(0xFFF0A868);

  /// Vert d'accent assombri, lisible en TEXTE sur fond blanc (contraste AA).
  static const Color accentText = Color(0xFF9A4A0F);

  /// Vert émeraude : réservé au badge « inspecté » et aux états conformes.
  static const Color emerald = Color(0xFF106E5F);

  static const Color ink = Color(0xFF121C2D);
  static const Color textSecondary = Color(0xFF5C6675);
  static const Color background = Color(0xFFF6F7F9);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE0E4EB);
  static const Color error = Color(0xFFB3261E);

  // --- Badges de statut : succès, information, en attente ---
  static const Color successBg = Color(0xFFE2F2EE);
  static const Color successFg = Color(0xFF0C5A4D);
  static const Color infoBg = Color(0xFFE8ECF3);
  static const Color infoFg = Color(0xFF23344F);
  static const Color pendingBg = Color(0xFFFDECD8);
  static const Color pendingFg = Color(0xFF8A4A06);
}

/// Rayons d'arrondi partagés.
class AppRadius {
  const AppRadius._();

  static const double sm = 12;
  static const double md = 14;
  static const double lg = 18;
}

/// Thème Material 3 de l'application (clair uniquement pour le MVP).
class AppTheme {
  const AppTheme._();

  /// Style « titre / prix » : Sora, chiffres tabulaires pour que les prix
  /// s'alignent d'une carte à l'autre.
  static TextStyle display({
    double size = 20,
    FontWeight weight = FontWeight.w600,
    Color color = AppColors.ink,
  }) {
    return GoogleFonts.sora(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: 1.25,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static ThemeData get lightTheme {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.primary,
      onPrimary: Colors.white,
      secondary: AppColors.accent,
      onSecondary: Colors.white,
      surface: AppColors.surface,
      onSurface: AppColors.ink,
      error: AppColors.error,
      outline: AppColors.border,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
    );

    // Inter pour le texte courant ; les titres passent en Sora.
    final inter = GoogleFonts.interTextTheme(base.textTheme).apply(
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    );
    final textTheme = inter.copyWith(
      headlineMedium: display(size: 24),
      headlineSmall: display(size: 21),
      titleLarge: display(size: 18),
      titleMedium: display(size: 16),
      bodyLarge: inter.bodyLarge?.copyWith(fontSize: 15, height: 1.45),
      bodyMedium: inter.bodyMedium?.copyWith(fontSize: 14, height: 1.45),
      bodySmall: inter.bodySmall?.copyWith(
        fontSize: 12.5,
        color: AppColors.textSecondary,
      ),
      labelLarge: inter.labelLarge?.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
    );

    OutlineInputBorder inputBorder(Color color, [double width = 1]) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: color, width: width),
      );
    }

    return base.copyWith(
      textTheme: textTheme,
      dividerColor: AppColors.border,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: display(size: 18),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 52),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          minimumSize: const Size(48, 52),
          textStyle: textTheme.labelLarge,
          side: const BorderSide(color: AppColors.primary),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          minimumSize: const Size(48, 48),
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        border: inputBorder(AppColors.border),
        enabledBorder: inputBorder(AppColors.border),
        focusedBorder: inputBorder(AppColors.primary, 2),
        errorBorder: inputBorder(AppColors.error),
        focusedErrorBorder: inputBorder(AppColors.error, 2),
        labelStyle: const TextStyle(color: AppColors.textSecondary),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.successBg,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return GoogleFonts.inter(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.primary : AppColors.textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? AppColors.primary : AppColors.textSecondary,
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        contentTextStyle: GoogleFonts.inter(color: Colors.white, fontSize: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
    );
  }
}
