import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

/// Grand titre d'écran (remplace l'AppBar sur les onglets principaux).
class ScreenHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const ScreenHeader({super.key, required this.title, this.subtitle, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm + 4, AppSpacing.md, AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.text.headlineMedium),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: context.text.bodySmall),
                ],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// En-tête de section : titre + action optionnelle à droite.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SectionHeader({super.key, required this.title, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(child: Text(title, style: context.text.titleMedium)),
          if (actionLabel != null && onAction != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}

/// Carte Obsidian Craft : surface graphite noble, bordure lumineuse fine et micro-profondeur.
class SurfaceCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;

  const SurfaceCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.color,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = context.tokens;
    final radius = BorderRadius.circular(AppRadius.lg);
    final baseBg = color ?? tokens.surface;
    final subtleBorder = borderColor ??
        (isDark
            ? Colors.white.withValues(alpha: 0.07)
            : tokens.border);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: tokens.cardShadowAlpha),
            blurRadius: isDark ? 16 : 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: baseBg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: subtleBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: isDark && color == null
                  ? LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        tokens.specularHighlight,
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.35],
                    )
                  : null,
            ),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Icône dans un carré arrondi teinté.
class IconTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;

  const IconTile({super.key, required this.icon, required this.color, this.size = 44});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = isDark ? (Color.lerp(color, Colors.white, 0.28) ?? color) : color;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.20 : 0.12),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, color: fg, size: size * 0.5),
    );
  }
}

/// Petite étiquette arrondie (domaine, statut, catégorie…).
class TagPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const TagPill({super.key, required this.label, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = isDark ? (Color.lerp(color, Colors.white, 0.28) ?? color) : color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.20 : 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg, semanticLabel: label),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelSmall?.copyWith(color: fg, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tuile de statistique : icône, valeur forte, libellé.
class StatTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String value;
  final String label;

  const StatTile({
    super.key,
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final isCompact = MediaQuery.sizeOf(context).width < 400;
    return SurfaceCard(
      padding: EdgeInsets.all(isCompact ? 12 : 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconTile(icon: icon, color: color, size: isCompact ? 32 : 36),
          SizedBox(height: isCompact ? AppSpacing.sm : AppSpacing.sm + 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AppTheme.monoStyle(
                fontSize: 21,
                fontWeight: FontWeight.w700,
                color: context.colors.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: context.text.bodySmall?.copyWith(fontSize: isCompact ? 11.5 : null),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// Anneau de progression avec libellé central.
class ProgressRing extends StatelessWidget {
  final double value;
  final double size;
  final Color color;
  final double stroke;
  final Widget? center;

  const ProgressRing({
    super.key,
    required this.value,
    this.size = 56,
    this.color = AppColors.brand,
    this.stroke = 6,
    this.center,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: value.clamp(0.0, 1.0),
              strokeWidth: stroke,
              strokeCap: StrokeCap.round,
              color: color,
              backgroundColor: color.withValues(alpha: 0.14),
            ),
          ),
          ?center,
        ],
      ),
    );
  }
}

/// Barre de progression arrondie.
class ProgressBar extends StatelessWidget {
  final double value;
  final Color color;
  final double height;

  const ProgressBar({super.key, required this.value, this.color = AppColors.brand, this.height = 8});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: LinearProgressIndicator(
        value: value.clamp(0.0, 1.0),
        minHeight: height,
        color: color,
        backgroundColor: color.withValues(alpha: 0.14),
      ),
    );
  }
}

/// Bouton principal pleine largeur tactile (relief inférieur type Mimo / Duolingo).
class PrimaryButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final Color? color;

  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.isLoading = false,
    this.color,
  });

  @override
  State<PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<PrimaryButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final enabled = !widget.isLoading && widget.onPressed != null;
    final bgColor = enabled ? (widget.color ?? tokens.brand) : tokens.surfaceAlt;
    final fgColor = enabled ? tokens.onBrand : tokens.textMuted;

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: enabled
            ? () {
                HapticFeedback.lightImpact();
                widget.onPressed?.call();
              }
            : null,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 90),
          scale: enabled && _pressed ? 0.985 : 1.0,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: double.infinity,
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            decoration: BoxDecoration(
              color: enabled
                  ? ( _pressed
                      ? Color.lerp(bgColor, Colors.black, 0.14)
                      : bgColor )
                  : bgColor,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: enabled
                    ? Colors.white.withValues(alpha: 0.14)
                    : tokens.border,
                width: 1,
              ),
            ),
            alignment: Alignment.center,
            child: widget.isLoading
                ? SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: fgColor,
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.icon != null) ...[
                        Icon(widget.icon, size: 20, color: fgColor),
                        const SizedBox(width: AppSpacing.sm),
                      ],
                      Flexible(
                        child: Text(
                          widget.label,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.labelLarge?.copyWith(
                            color: fgColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Bandeau d'erreur inline (formulaires).
class InlineError extends StatelessWidget {
  final String message;

  const InlineError({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: context.text.bodyMedium?.copyWith(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
  }
}

/// Logo géométrique DailyStack (Charte v2 « Cobalt & Flamme ») :
/// double strate architecturale Cobalt surmontée d'une flamme quotidienne Ambre/Orange.
class AppLogo extends StatelessWidget {
  final double size;

  const AppLogo({super.key, this.size = 64});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final radius = BorderRadius.circular(size * 0.26);
    return Semantics(
      label: 'Logo DailyStack',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              tokens.emblemBgTop,
              tokens.emblemBgBottom,
            ],
          ),
          border: Border.all(
            color: tokens.emblemBorder,
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: tokens.brand.withValues(alpha: 0.22),
              blurRadius: size * 0.24,
              offset: Offset(0, size * 0.08),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: CustomPaint(
            size: Size(size, size),
            painter: _DsGlassLogoPainter(tokens: tokens),
          ),
        ),
      ),
    );
  }
}

/// Monogramme « DS » en couches de verre 3D lumineux (Obsidienne + Violet + Blanc pur).
class _DsGlassLogoPainter extends CustomPainter {
  final AppThemeTokens tokens;
  const _DsGlassLogoPainter({required this.tokens});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Halo ambiant violet diffus sur fond obsidienne
    final glowPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.15, -0.15),
        radius: 0.78,
        colors: [
          tokens.brand.withValues(alpha: 0.34),
          tokens.brandBright.withValues(alpha: 0.10),
          Colors.transparent,
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), glowPaint);

    // 2. Reflet vitré diagonal très subtil en haut à gauche
    final sheenPath = Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.78, 0)
      ..lineTo(0, h * 0.62)
      ..close();
    final sheenPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.08),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w * 0.78, h * 0.62));
    canvas.drawPath(sheenPath, sheenPaint);

    final strokeW = w * 0.092;

    // 3. Couche arrière (verre violet lumineux) : Lettre « D » géométrique
    final dRect = Rect.fromLTWH(w * 0.22, h * 0.26, w * 0.34, h * 0.44);
    final dPath = Path()
      ..moveTo(dRect.left, dRect.top)
      ..lineTo(dRect.left + dRect.width * 0.38, dRect.top)
      ..arcTo(
        Rect.fromLTRB(
          dRect.left + dRect.width * 0.02,
          dRect.top,
          dRect.right,
          dRect.bottom,
        ),
        -1.57079632679,
        3.14159265359,
        false,
      )
      ..lineTo(dRect.left, dRect.bottom)
      ..close();

    // Ombre portée du « D »
    canvas.drawPath(
      dPath.shift(Offset(0, h * 0.03)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.46)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeJoin = StrokeJoin.round
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.035),
    );

    // Remplissage verre translucide interne du « D »
    canvas.drawPath(
      dPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            tokens.brand.withValues(alpha: 0.24),
            tokens.brandDark.withValues(alpha: 0.12),
          ],
        ).createShader(dRect),
    );

    // Contour principal du « D » en dégradé violet lumineux
    canvas.drawPath(
      dPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            tokens.brandBright,
            tokens.brand,
            tokens.brandDark,
          ],
        ).createShader(dRect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    // 4. Couche avant (verre blanc pur / lilas) : Lettre « S » superposée
    final sLeft = w * 0.50;
    final sRight = w * 0.76;
    final sTop = h * 0.31;
    final sMid = h * 0.525;
    final sBot = h * 0.74;

    final sPath = Path()
      ..moveTo(sRight, sTop + (sMid - sTop) * 0.16)
      ..cubicTo(
        sRight - w * 0.03,
        sTop - h * 0.035,
        sLeft - w * 0.015,
        sTop - h * 0.02,
        sLeft,
        sTop + (sMid - sTop) * 0.46,
      )
      ..cubicTo(
        sLeft + w * 0.01,
        sMid - h * 0.01,
        sRight + w * 0.015,
        sMid + h * 0.01,
        sRight,
        sMid + (sBot - sMid) * 0.54,
      )
      ..cubicTo(
        sRight - w * 0.01,
        sBot + h * 0.035,
        sLeft + w * 0.015,
        sBot + h * 0.025,
        sLeft - w * 0.01,
        sBot - (sBot - sMid) * 0.14,
      );

    final sRect = Rect.fromLTRB(sLeft, sTop, sRight, sBot);

    // Ombre 3D projetée par le « S » sur le « D »
    canvas.drawPath(
      sPath.shift(Offset(-w * 0.022, h * 0.032)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.58)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW * 1.18
        ..strokeCap = StrokeCap.round
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.038),
    );

    // Halo violet doux autour du « S »
    canvas.drawPath(
      sPath,
      Paint()
        ..color = tokens.brandBright.withValues(alpha: 0.32)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW * 1.24
        ..strokeCap = StrokeCap.round
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.028),
    );

    // Corps verre blanc -> lilas du « S »
    canvas.drawPath(
      sPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white,
            Color.lerp(Colors.white, tokens.brandBright, 0.28)!,
          ],
        ).createShader(sRect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _DsGlassLogoPainter oldDelegate) =>
      oldDelegate.tokens != tokens;
}
