import 'package:flutter/material.dart';

/// Presets de thèmes disponibles pour DailyStack.
///
/// Pour changer tout le design de l'application (couleurs, surfaces, dock,
/// blocs de code, boutons, reflets), il suffit de modifier [AppThemeConfig.activePreset]
/// ou d'ajouter un nouveau preset ici sans toucher aux écrans.
enum AppThemePreset {
  cleanBlueLight,
  violetObsidian,
  obsidianCraft,
  cobaltStudio,
}

class AppThemeConfig {
  AppThemeConfig._();

  /// Thème actif par défaut dans toute l'application.
  static const AppThemePreset activePreset = AppThemePreset.cleanBlueLight;
}

/// Tokens visuels sémantiques injectés dans [ThemeData.extensions].
/// Accessibles partout via `context.tokens`.
@immutable
class AppThemeTokens extends ThemeExtension<AppThemeTokens> {
  // Surfaces & fondations
  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color surfaceElevated;
  final Color border;
  final Color specularHighlight;
  final Color ambientGlow;
  final double cardShadowAlpha;

  // Typographie
  final Color textPrimary;
  final Color textBody;
  final Color textMuted;

  // Marque & actions
  final Color brand;
  final Color brandBright;
  final Color brandDark;
  final Color brandSoft;
  final Color onBrand;

  // Sémantiques
  final Color success;
  final Color error;
  final Color warning;
  final Color warningFg;
  final Color streak;
  final Color flameGold;

  // Dock flottant
  final Color dockBackground;
  final Color dockBorder;

  // Bloc de code IDE
  final Color codeBackground;
  final Color codeHeader;
  final Color codeBorder;
  final Color codeText;
  final Color codeMuted;
  final Color codeLangAccent;
  final Color codeKeyword;
  final Color codeString;
  final Color codeComment;
  final Color codeNumber;
  final Color codeAnnotation;

  // Emblème / Logo
  final Color emblemBgTop;
  final Color emblemBgBottom;
  final Color emblemBorder;

  const AppThemeTokens({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.surfaceElevated,
    required this.border,
    required this.specularHighlight,
    required this.ambientGlow,
    required this.cardShadowAlpha,
    required this.textPrimary,
    required this.textBody,
    required this.textMuted,
    required this.brand,
    required this.brandBright,
    required this.brandDark,
    required this.brandSoft,
    required this.onBrand,
    required this.success,
    required this.error,
    required this.warning,
    required this.warningFg,
    required this.streak,
    required this.flameGold,
    required this.dockBackground,
    required this.dockBorder,
    required this.codeBackground,
    required this.codeHeader,
    required this.codeBorder,
    required this.codeText,
    required this.codeMuted,
    required this.codeLangAccent,
    required this.codeKeyword,
    required this.codeString,
    required this.codeComment,
    required this.codeNumber,
    required this.codeAnnotation,
    required this.emblemBgTop,
    required this.emblemBgBottom,
    required this.emblemBorder,
  });

  static AppThemeTokens forPreset(
    AppThemePreset preset,
    Brightness brightness,
  ) {
    final isDark = brightness == Brightness.dark;
    return switch (preset) {
      AppThemePreset.cleanBlueLight => cleanBlue,
      AppThemePreset.violetObsidian =>
        isDark ? violetDark : violetLight,
      AppThemePreset.obsidianCraft =>
        isDark ? obsidianDark : obsidianLight,
      AppThemePreset.cobaltStudio =>
        isDark ? cobaltDark : cobaltLight,
    };
  }

  static const AppThemeTokens cleanBlue = AppThemeTokens(
    background: Color(0xFFF8FAFC),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF1F5F9),
    surfaceElevated: Color(0xFFFFFFFF),
    border: Color(0xFFE2E8F0),
    specularHighlight: Color(0x00FFFFFF),
    ambientGlow: Color(0xFF2563EB),
    cardShadowAlpha: 0.05,
    textPrimary: Color(0xFF0F172A),
    textBody: Color(0xFF334155),
    textMuted: Color(0xFF64748B),
    brand: Color(0xFF2563EB),
    brandBright: Color(0xFF1D4ED8),
    brandDark: Color(0xFF1E40AF),
    brandSoft: Color(0xFFEFF6FF),
    onBrand: Color(0xFFFFFFFF),
    success: Color(0xFF16A34A),
    error: Color(0xFFDC2626),
    warning: Color(0xFFD97706),
    warningFg: Color(0xFFB45309),
    streak: Color(0xFFF59E0B),
    flameGold: Color(0xFFFBBF24),
    dockBackground: Color(0xF5FFFFFF),
    dockBorder: Color(0xFFE2E8F0),
    codeBackground: Color(0xFF0F172A),
    codeHeader: Color(0xFF1E293B),
    codeBorder: Color(0xFF334155),
    codeText: Color(0xFFE2E8F0),
    codeMuted: Color(0xFF94A3B8),
    codeLangAccent: Color(0xFF38BDF8),
    codeKeyword: Color(0xFFC084FC),
    codeString: Color(0xFF34D399),
    codeComment: Color(0xFF64748B),
    codeNumber: Color(0xFF38BDF8),
    codeAnnotation: Color(0xFFFBBF24),
    emblemBgTop: Color(0xFF0F172A),
    emblemBgBottom: Color(0xFF0F172A),
    emblemBorder: Color(0xFF1E293B),
  );

  static const AppThemeTokens violetDark = AppThemeTokens(
    background: Color(0xFF070709),
    surface: Color(0xFF0E0E12),
    surfaceAlt: Color(0xFF14141A),
    surfaceElevated: Color(0xFF191920),
    border: Color(0xFF1E1E26),
    specularHighlight: Color(0x06FFFFFF),
    ambientGlow: Color(0xFF4C399E),
    cardShadowAlpha: 0.34,
    textPrimary: Color(0xFFD4D4DC),
    textBody: Color(0xFFB4B4C0),
    textMuted: Color(0xFF6E6E7C),
    brand: Color(0xFF5B46B8),
    brandBright: Color(0xFF7E6CC9),
    brandDark: Color(0xFF43328E),
    brandSoft: Color(0xFF161229),
    onBrand: Color(0xFFE8E6F5),
    success: Color(0xFF1D9A52),
    error: Color(0xFFC94444),
    warning: Color(0xFFC9821E),
    warningFg: Color(0xFFC9821E),
    streak: Color(0xFFC9821E),
    flameGold: Color(0xFFD9A043),
    dockBackground: Color(0xF00D0D12),
    dockBorder: Color(0x0FFFFFFF),
    codeBackground: Color(0xFF0A0A0E),
    codeHeader: Color(0xFF101016),
    codeBorder: Color(0xFF1D1D26),
    codeText: Color(0xFFC8CDD8),
    codeMuted: Color(0xFF757B8A),
    codeLangAccent: Color(0xFF7E6CC9),
    codeKeyword: Color(0xFF9F7AEA),
    codeString: Color(0xFF2EA87A),
    codeComment: Color(0xFF5B6475),
    codeNumber: Color(0xFF4EA0C9),
    codeAnnotation: Color(0xFFD9A043),
    emblemBgTop: Color(0xFF121218),
    emblemBgBottom: Color(0xFF07070A),
    emblemBorder: Color(0xFF22222C),
  );

  static const AppThemeTokens violetLight = AppThemeTokens(
    background: Color(0xFFFAF9F6),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF1F1EE),
    surfaceElevated: Color(0xFFFFFFFF),
    border: Color(0xFFE5E7EB),
    specularHighlight: Color(0x80FFFFFF),
    ambientGlow: Color(0xFF7C3AED),
    cardShadowAlpha: 0.04,
    textPrimary: Color(0xFF111827),
    textBody: Color(0xFF1F2937),
    textMuted: Color(0xFF64748B),
    brand: Color(0xFF7C3AED),
    brandBright: Color(0xFF8B5CF6),
    brandDark: Color(0xFF5B21B6),
    brandSoft: Color(0xFFEDE9FE),
    onBrand: Color(0xFFFFFFFF),
    success: Color(0xFF16A34A),
    error: Color(0xFFDC2626),
    warning: Color(0xFFF59E0B),
    warningFg: Color(0xFFB45309),
    streak: Color(0xFFF59E0B),
    flameGold: Color(0xFFFBBF24),
    dockBackground: Color(0xF2FFFFFF),
    dockBorder: Color(0xFFE5E7EB),
    codeBackground: Color(0xFF0D0D12),
    codeHeader: Color(0xFF14141B),
    codeBorder: Color(0xFF23232E),
    codeText: Color(0xFFE2E8F0),
    codeMuted: Color(0xFF94A3B8),
    codeLangAccent: Color(0xFFA78BFA),
    codeKeyword: Color(0xFFC084FC),
    codeString: Color(0xFF34D399),
    codeComment: Color(0xFF64748B),
    codeNumber: Color(0xFF38BDF8),
    codeAnnotation: Color(0xFFFBBF24),
    emblemBgTop: Color(0xFF15151C),
    emblemBgBottom: Color(0xFF09090D),
    emblemBorder: Color(0xFF272732),
  );

  static const AppThemeTokens obsidianDark = AppThemeTokens(
    background: Color(0xFF09090B),
    surface: Color(0xFF121216),
    surfaceAlt: Color(0xFF18181F),
    surfaceElevated: Color(0xFF1D1D25),
    border: Color(0xFF22222A),
    specularHighlight: Color(0x12FFFFFF),
    ambientGlow: Color(0xFF22C55E),
    cardShadowAlpha: 0.28,
    textPrimary: Color(0xFFFAFAFA),
    textBody: Color(0xFFE4E4E7),
    textMuted: Color(0xFF8E8E9A),
    brand: Color(0xFF22C55E),
    brandBright: Color(0xFF4ADE80),
    brandDark: Color(0xFF15803D),
    brandSoft: Color(0xFF052E16),
    onBrand: Color(0xFF04140E),
    success: Color(0xFF22C55E),
    error: Color(0xFFEF4444),
    warning: Color(0xFFF59E0B),
    warningFg: Color(0xFFF59E0B),
    streak: Color(0xFFF59E0B),
    flameGold: Color(0xFFFBBF24),
    dockBackground: Color(0xE614141A),
    dockBorder: Color(0x17FFFFFF),
    codeBackground: Color(0xFF0D0D12),
    codeHeader: Color(0xFF14141B),
    codeBorder: Color(0xFF23232E),
    codeText: Color(0xFFE2E8F0),
    codeMuted: Color(0xFF94A3B8),
    codeLangAccent: Color(0xFF38BDF8),
    codeKeyword: Color(0xFFC084FC),
    codeString: Color(0xFF34D399),
    codeComment: Color(0xFF64748B),
    codeNumber: Color(0xFF38BDF8),
    codeAnnotation: Color(0xFFFBBF24),
    emblemBgTop: Color(0xFF15151C),
    emblemBgBottom: Color(0xFF09090D),
    emblemBorder: Color(0xFF272732),
  );

  static const AppThemeTokens obsidianLight = AppThemeTokens(
    background: Color(0xFFFAF9F6),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF1F1EE),
    surfaceElevated: Color(0xFFFFFFFF),
    border: Color(0xFFE5E7EB),
    specularHighlight: Color(0x80FFFFFF),
    ambientGlow: Color(0xFF22C55E),
    cardShadowAlpha: 0.04,
    textPrimary: Color(0xFF111827),
    textBody: Color(0xFF1F2937),
    textMuted: Color(0xFF64748B),
    brand: Color(0xFF16A34A),
    brandBright: Color(0xFF22C55E),
    brandDark: Color(0xFF15803D),
    brandSoft: Color(0xFFDCFCE7),
    onBrand: Color(0xFFFFFFFF),
    success: Color(0xFF16A34A),
    error: Color(0xFFDC2626),
    warning: Color(0xFFF59E0B),
    warningFg: Color(0xFFB45309),
    streak: Color(0xFFF59E0B),
    flameGold: Color(0xFFFBBF24),
    dockBackground: Color(0xF2FFFFFF),
    dockBorder: Color(0xFFE5E7EB),
    codeBackground: Color(0xFF0D0D12),
    codeHeader: Color(0xFF14141B),
    codeBorder: Color(0xFF23232E),
    codeText: Color(0xFFE2E8F0),
    codeMuted: Color(0xFF94A3B8),
    codeLangAccent: Color(0xFF38BDF8),
    codeKeyword: Color(0xFFC084FC),
    codeString: Color(0xFF34D399),
    codeComment: Color(0xFF64748B),
    codeNumber: Color(0xFF38BDF8),
    codeAnnotation: Color(0xFFFBBF24),
    emblemBgTop: Color(0xFF15151C),
    emblemBgBottom: Color(0xFF09090D),
    emblemBorder: Color(0xFF272732),
  );

  static const AppThemeTokens cobaltDark = AppThemeTokens(
    background: Color(0xFF0A0E17),
    surface: Color(0xFF111827),
    surfaceAlt: Color(0xFF182235),
    surfaceElevated: Color(0xFF1F2B42),
    border: Color(0xFF26334D),
    specularHighlight: Color(0x14FFFFFF),
    ambientGlow: Color(0xFF38BDF8),
    cardShadowAlpha: 0.30,
    textPrimary: Color(0xFFF8FAFC),
    textBody: Color(0xFFE2E8F0),
    textMuted: Color(0xFF94A3B8),
    brand: Color(0xFF3B82F6),
    brandBright: Color(0xFF60A5FA),
    brandDark: Color(0xFF1D4ED8),
    brandSoft: Color(0xFF172554),
    onBrand: Color(0xFFFFFFFF),
    success: Color(0xFF22C55E),
    error: Color(0xFFEF4444),
    warning: Color(0xFFF59E0B),
    warningFg: Color(0xFFF59E0B),
    streak: Color(0xFFF59E0B),
    flameGold: Color(0xFFFBBF24),
    dockBackground: Color(0xE6111827),
    dockBorder: Color(0x1AFFFFFF),
    codeBackground: Color(0xFF090D16),
    codeHeader: Color(0xFF101726),
    codeBorder: Color(0xFF1E293B),
    codeText: Color(0xFFE2E8F0),
    codeMuted: Color(0xFF94A3B8),
    codeLangAccent: Color(0xFF38BDF8),
    codeKeyword: Color(0xFFC084FC),
    codeString: Color(0xFF34D399),
    codeComment: Color(0xFF64748B),
    codeNumber: Color(0xFF38BDF8),
    codeAnnotation: Color(0xFFFBBF24),
    emblemBgTop: Color(0xFF141D2E),
    emblemBgBottom: Color(0xFF0A0E17),
    emblemBorder: Color(0xFF26334D),
  );

  static const AppThemeTokens cobaltLight = obsidianLight;

  @override
  AppThemeTokens copyWith({
    Color? background,
    Color? surface,
    Color? surfaceAlt,
    Color? surfaceElevated,
    Color? border,
    Color? specularHighlight,
    Color? ambientGlow,
    double? cardShadowAlpha,
    Color? textPrimary,
    Color? textBody,
    Color? textMuted,
    Color? brand,
    Color? brandBright,
    Color? brandDark,
    Color? brandSoft,
    Color? onBrand,
    Color? success,
    Color? error,
    Color? warning,
    Color? warningFg,
    Color? streak,
    Color? flameGold,
    Color? dockBackground,
    Color? dockBorder,
    Color? codeBackground,
    Color? codeHeader,
    Color? codeBorder,
    Color? codeText,
    Color? codeMuted,
    Color? codeLangAccent,
    Color? codeKeyword,
    Color? codeString,
    Color? codeComment,
    Color? codeNumber,
    Color? codeAnnotation,
    Color? emblemBgTop,
    Color? emblemBgBottom,
    Color? emblemBorder,
  }) {
    return AppThemeTokens(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      border: border ?? this.border,
      specularHighlight: specularHighlight ?? this.specularHighlight,
      ambientGlow: ambientGlow ?? this.ambientGlow,
      cardShadowAlpha: cardShadowAlpha ?? this.cardShadowAlpha,
      textPrimary: textPrimary ?? this.textPrimary,
      textBody: textBody ?? this.textBody,
      textMuted: textMuted ?? this.textMuted,
      brand: brand ?? this.brand,
      brandBright: brandBright ?? this.brandBright,
      brandDark: brandDark ?? this.brandDark,
      brandSoft: brandSoft ?? this.brandSoft,
      onBrand: onBrand ?? this.onBrand,
      success: success ?? this.success,
      error: error ?? this.error,
      warning: warning ?? this.warning,
      warningFg: warningFg ?? this.warningFg,
      streak: streak ?? this.streak,
      flameGold: flameGold ?? this.flameGold,
      dockBackground: dockBackground ?? this.dockBackground,
      dockBorder: dockBorder ?? this.dockBorder,
      codeBackground: codeBackground ?? this.codeBackground,
      codeHeader: codeHeader ?? this.codeHeader,
      codeBorder: codeBorder ?? this.codeBorder,
      codeText: codeText ?? this.codeText,
      codeMuted: codeMuted ?? this.codeMuted,
      codeLangAccent: codeLangAccent ?? this.codeLangAccent,
      codeKeyword: codeKeyword ?? this.codeKeyword,
      codeString: codeString ?? this.codeString,
      codeComment: codeComment ?? this.codeComment,
      codeNumber: codeNumber ?? this.codeNumber,
      codeAnnotation: codeAnnotation ?? this.codeAnnotation,
      emblemBgTop: emblemBgTop ?? this.emblemBgTop,
      emblemBgBottom: emblemBgBottom ?? this.emblemBgBottom,
      emblemBorder: emblemBorder ?? this.emblemBorder,
    );
  }

  @override
  AppThemeTokens lerp(ThemeExtension<AppThemeTokens>? other, double t) {
    if (other is! AppThemeTokens) return this;
    return AppThemeTokens(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      border: Color.lerp(border, other.border, t)!,
      specularHighlight: Color.lerp(specularHighlight, other.specularHighlight, t)!,
      ambientGlow: Color.lerp(ambientGlow, other.ambientGlow, t)!,
      cardShadowAlpha:
          cardShadowAlpha + (other.cardShadowAlpha - cardShadowAlpha) * t,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textBody: Color.lerp(textBody, other.textBody, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      brand: Color.lerp(brand, other.brand, t)!,
      brandBright: Color.lerp(brandBright, other.brandBright, t)!,
      brandDark: Color.lerp(brandDark, other.brandDark, t)!,
      brandSoft: Color.lerp(brandSoft, other.brandSoft, t)!,
      onBrand: Color.lerp(onBrand, other.onBrand, t)!,
      success: Color.lerp(success, other.success, t)!,
      error: Color.lerp(error, other.error, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningFg: Color.lerp(warningFg, other.warningFg, t)!,
      streak: Color.lerp(streak, other.streak, t)!,
      flameGold: Color.lerp(flameGold, other.flameGold, t)!,
      dockBackground: Color.lerp(dockBackground, other.dockBackground, t)!,
      dockBorder: Color.lerp(dockBorder, other.dockBorder, t)!,
      codeBackground: Color.lerp(codeBackground, other.codeBackground, t)!,
      codeHeader: Color.lerp(codeHeader, other.codeHeader, t)!,
      codeBorder: Color.lerp(codeBorder, other.codeBorder, t)!,
      codeText: Color.lerp(codeText, other.codeText, t)!,
      codeMuted: Color.lerp(codeMuted, other.codeMuted, t)!,
      codeLangAccent: Color.lerp(codeLangAccent, other.codeLangAccent, t)!,
      codeKeyword: Color.lerp(codeKeyword, other.codeKeyword, t)!,
      codeString: Color.lerp(codeString, other.codeString, t)!,
      codeComment: Color.lerp(codeComment, other.codeComment, t)!,
      codeNumber: Color.lerp(codeNumber, other.codeNumber, t)!,
      codeAnnotation: Color.lerp(codeAnnotation, other.codeAnnotation, t)!,
      emblemBgTop: Color.lerp(emblemBgTop, other.emblemBgTop, t)!,
      emblemBgBottom: Color.lerp(emblemBgBottom, other.emblemBgBottom, t)!,
      emblemBorder: Color.lerp(emblemBorder, other.emblemBorder, t)!,
    );
  }
}
