import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'theme_tokens.dart';

export 'theme_tokens.dart';

/// Couleurs de marque et sémantiques (Charte « Violet Obsidian » : Graphite Pur, Violet Lumineux & Ambre).
class AppColors {
  AppColors._();

  // Marque (Violet lumineux & précis)
  static const Color brand = Color(0xFF7C3AED);
  static const Color brandBright = Color(0xFFA78BFA);
  static const Color brandDark = Color(0xFF5B21B6);
  static const Color brandSoft = Color(0xFF1E103C);

  // Accent Flamme / Énergie quotidienne (Ambre cuivré & Or)
  static const Color flameGold = Color(0xFFFBBF24);
  static const Color emblemBgTop = Color(0xFF15151C);
  static const Color emblemBgBottom = Color(0xFF09090D);
  static const Color emblemBorder = Color(0xFF272732);

  // Domaines (Java en Ambre, Spring Boot en Violet — le vert reste réservé aux succès quiz)
  static const Color backend = Color(0xFFA78BFA);
  static const Color javaAccent = Color(0xFFF59E0B);
  static const Color devops = Color(0xFF38BDF8);

  // Sémantiques
  static const Color success = Color(0xFF22C55E);
  static const Color error = Color(0xFFEF4444);
  static const Color warning = Color(0xFFF59E0B);
  static const Color streak = Color(0xFFF59E0B);

  // Neutres clairs (conservés pour compatibilité)
  static const Color lightBackground = Color(0xFFFAF9F6);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceAlt = Color(0xFFF1F1EE);
  static const Color lightTextPrimary = Color(0xFF111827);
  static const Color lightTextSecondary = Color(0xFF64748B);
  static const Color lightBorder = Color(0xFFE5E7EB);

  // Neutres sombres ("Obsidian Craft" Graphite Pur)
  static const Color darkBackground = Color(0xFF09090B);
  static const Color darkSurface = Color(0xFF121216);
  static const Color darkSurfaceAlt = Color(0xFF18181F);
  static const Color darkTextPrimary = Color(0xFFFAFAFA);
  static const Color darkTextBody = Color(0xFFE4E4E7);
  static const Color darkTextSecondary = Color(0xFF8E8E9A);
  static const Color darkBorder = Color(0xFF22222A);
}

class AppSpacing {
  AppSpacing._();

  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 16.0;
  static const double lg = 24.0;
  static const double xl = 32.0;
  static const double xxl = 48.0;
}

class AppRadius {
  AppRadius._();

  static const double sm = 10.0;
  static const double md = 14.0;
  static const double lg = 20.0;
  static const double pill = 999.0;
}

/// Neutres dépendants du mode clair/sombre, accessibles via `context.palette`.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final Color surfaceAlt;
  final Color border;
  final Color textMuted;

  const AppPalette({
    required this.surfaceAlt,
    required this.border,
    required this.textMuted,
  });

  static const light = AppPalette(
    surfaceAlt: AppColors.lightSurfaceAlt,
    border: AppColors.lightBorder,
    textMuted: AppColors.lightTextSecondary,
  );

  static const dark = AppPalette(
    surfaceAlt: AppColors.darkSurfaceAlt,
    border: AppColors.darkBorder,
    textMuted: AppColors.darkTextSecondary,
  );

  @override
  AppPalette copyWith({Color? surfaceAlt, Color? border, Color? textMuted}) {
    return AppPalette(
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      border: border ?? this.border,
      textMuted: textMuted ?? this.textMuted,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
      border: Color.lerp(border, other.border, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
    );
  }
}

extension AppThemeContext on BuildContext {
  AppThemeTokens get tokens =>
      Theme.of(this).extension<AppThemeTokens>() ??
      AppThemeTokens.forPreset(
        AppThemeConfig.activePreset,
        Theme.of(this).brightness,
      );
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? AppPalette.dark
          : AppPalette.light);
  TextTheme get text => Theme.of(this).textTheme;
  ColorScheme get colors => Theme.of(this).colorScheme;
  Color get warningFg => tokens.warningFg;
}

class AppTheme {
  AppTheme._();

  static ThemeData light([
    AppThemePreset preset = AppThemeConfig.activePreset,
  ]) =>
      _build(
        brightness: Brightness.light,
        tokens: AppThemeTokens.forPreset(preset, Brightness.light),
      );

  static ThemeData dark([
    AppThemePreset preset = AppThemeConfig.activePreset,
  ]) =>
      _build(
        brightness: Brightness.dark,
        tokens: AppThemeTokens.forPreset(preset, Brightness.dark),
      );

  static ThemeData _build({
    required Brightness brightness,
    required AppThemeTokens tokens,
  }) {
    final isDark = brightness == Brightness.dark;
    final activeBrand = isDark ? tokens.brandBright : tokens.brand;
    final palette = AppPalette(
      surfaceAlt: tokens.surfaceAlt,
      border: tokens.border,
      textMuted: tokens.textMuted,
    );
    final colorScheme = ColorScheme.fromSeed(
      seedColor: tokens.brand,
      brightness: brightness,
    ).copyWith(
      primary: activeBrand,
      onPrimary: tokens.onBrand,
      surface: tokens.surface,
      onSurface: tokens.textPrimary,
      error: tokens.error,
      outline: tokens.border,
      outlineVariant: tokens.border,
    );

    final textTheme = _textTheme(
      tokens.textPrimary,
      tokens.textBody,
      tokens.textMuted,
    );
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
    );
    final buttonText = textTheme.labelLarge;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: tokens.background,
      textTheme: textTheme,
      extensions: [tokens, palette],
      splashFactory: InkSparkle.splashFactory,
      dividerTheme: DividerThemeData(color: tokens.border, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.background,
        foregroundColor: tokens.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: tokens.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: tokens.border),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: tokens.brand,
          foregroundColor: tokens.onBrand,
          disabledBackgroundColor: tokens.surfaceAlt,
          disabledForegroundColor: tokens.textMuted,
          elevation: 0,
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: tokens.textPrimary,
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          side: BorderSide(color: tokens.border, width: 1.5),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: activeBrand,
          minimumSize: const Size(44, 44),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(44, 44)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? tokens.surfaceAlt : tokens.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle: textTheme.bodyMedium?.copyWith(color: tokens.textMuted),
        labelStyle: textTheme.bodyMedium?.copyWith(color: tokens.textMuted),
        prefixIconColor: tokens.textMuted,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: tokens.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: tokens.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(
            color: activeBrand,
            width: 1.5,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: tokens.error, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: tokens.error, width: 1.5),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: tokens.surface,
        selectedColor: isDark ? tokens.brand.withValues(alpha: 0.25) : tokens.brandSoft,
        side: BorderSide(color: tokens.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.pill)),
        labelStyle: textTheme.labelMedium,
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: tokens.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        indicatorColor: tokens.brand.withValues(alpha: 0.18),
        indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.pill)),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? activeBrand : tokens.textMuted,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelSmall?.copyWith(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? activeBrand : tokens.textMuted,
          );
        }),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: tokens.brand,
        linearTrackColor: tokens.surfaceAlt,
        circularTrackColor: tokens.surfaceAlt,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? tokens.onBrand : null,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? tokens.brand : null,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor:
              isDark ? tokens.brand.withValues(alpha: 0.25) : tokens.brandSoft,
          selectedForegroundColor: isDark ? tokens.textPrimary : tokens.brandDark,
          side: BorderSide(color: tokens.border),
          textStyle: textTheme.labelMedium,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: tokens.textMuted,
        titleTextStyle: textTheme.titleSmall,
        subtitleTextStyle: textTheme.bodySmall,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        minVerticalPadding: 12,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? tokens.surfaceAlt : tokens.textPrimary,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: isDark ? tokens.textPrimary : tokens.surface,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      ),
      badgeTheme: BadgeThemeData(backgroundColor: tokens.error),
    );
  }

  static TextStyle monoStyle({
    double fontSize = 13,
    FontWeight fontWeight = FontWeight.w600,
    Color? color,
  }) {
    return GoogleFonts.jetBrainsMono(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static TextTheme _textTheme(Color primary, Color body, Color muted) {
    final base = GoogleFonts.interTextTheme();
    TextStyle? s(TextStyle? style, double size, FontWeight weight,
            {double height = 1.35, double spacing = 0, Color? color}) =>
        style?.copyWith(
          fontSize: size,
          fontWeight: weight,
          height: height,
          letterSpacing: spacing,
          color: color ?? primary,
        );

    TextStyle heading(double size, FontWeight weight,
            {double height = 1.18, double spacing = -0.4}) =>
        GoogleFonts.spaceGrotesk(
          fontSize: size,
          fontWeight: weight,
          height: height,
          letterSpacing: spacing,
          color: primary,
        );

    return base.copyWith(
      displaySmall: heading(34, FontWeight.w700, height: 1.12, spacing: -1.0),
      headlineLarge: heading(30, FontWeight.w700, height: 1.15, spacing: -0.8),
      headlineMedium: heading(26, FontWeight.w700, height: 1.18, spacing: -0.6),
      headlineSmall: heading(22, FontWeight.w700, height: 1.22, spacing: -0.4),
      titleLarge: heading(19, FontWeight.w700, height: 1.25, spacing: -0.2),
      titleMedium: s(base.titleMedium, 16, FontWeight.w600, spacing: -0.1),
      titleSmall: s(base.titleSmall, 14, FontWeight.w600),
      bodyLarge: s(base.bodyLarge, 15.5, FontWeight.w400, height: 1.65, color: body),
      bodyMedium: s(base.bodyMedium, 14.5, FontWeight.w400, height: 1.55, color: body),
      bodySmall: s(base.bodySmall, 13, FontWeight.w500, height: 1.45, color: muted),
      labelLarge: s(base.labelLarge, 14.5, FontWeight.w600),
      labelMedium: s(base.labelMedium, 13, FontWeight.w600),
      labelSmall: s(base.labelSmall, 11.5, FontWeight.w600, spacing: 0.2),
    );
  }
}
