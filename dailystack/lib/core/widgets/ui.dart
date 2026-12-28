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
    final radius = BorderRadius.circular(AppRadius.lg);
    final baseBg = color ?? context.colors.surface;
    final subtleBorder = borderColor ??
        (isDark
            ? Colors.white.withValues(alpha: 0.07)
            : context.palette.border);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.04),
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
                        Colors.white.withValues(alpha: 0.03),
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
    final enabled = !widget.isLoading && widget.onPressed != null;
    final bgColor = enabled
        ? (widget.color ?? AppColors.brand)
        : context.palette.surfaceAlt;
    final lipColor = enabled
        ? (Color.lerp(bgColor, Colors.black, 0.34) ?? AppColors.brandDark)
        : context.palette.border;
    final fgColor = enabled ? const Color(0xFF04140E) : context.palette.textMuted;
    final lipHeight = (enabled && !_pressed) ? 4.0 : 1.0;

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
            duration: const Duration(milliseconds: 90),
            width: double.infinity,
            margin: EdgeInsets.only(top: enabled && _pressed ? 2.5 : 0.0),
            padding: EdgeInsets.only(bottom: lipHeight),
            decoration: BoxDecoration(
              color: lipColor,
              borderRadius: BorderRadius.circular(AppRadius.md),
              boxShadow: enabled
                  ? [
                      BoxShadow(
                        color: bgColor.withValues(alpha: 0.24),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ]
                  : null,
            ),
            child: Container(
              height: 50,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              decoration: BoxDecoration(
                color: enabled ? null : bgColor,
                gradient: enabled
                    ? LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color.lerp(bgColor, Colors.white, 0.08) ?? bgColor,
                          bgColor,
                        ],
                      )
                    : null,
                borderRadius: BorderRadius.circular(AppRadius.md),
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
    final radius = BorderRadius.circular(size * 0.26);
    return Semantics(
      label: 'Logo DailyStack',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.emblemBgTop,
              AppColors.emblemBgBottom,
            ],
          ),
          border: Border.all(
            color: AppColors.emblemBorder,
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.brand.withValues(alpha: 0.18),
              blurRadius: size * 0.22,
              offset: Offset(0, size * 0.08),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: CustomPaint(
            size: Size(size, size),
            painter: _StackLogoPainter(),
          ),
        ),
      ),
    );
  }
}

class _StackLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;

    // Halo subtil derrière la flamme
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          AppColors.streak.withValues(alpha: 0.22),
          AppColors.brandBright.withValues(alpha: 0.0),
        ],
      ).createShader(
        Rect.fromCircle(center: Offset(cx, h * 0.36), radius: w * 0.34),
      );
    canvas.drawCircle(Offset(cx, h * 0.36), w * 0.34, glowPaint);

    void drawChevronLayer({
      required double topY,
      required double halfW,
      required double wingDrop,
      required double thickness,
      required List<Color> colors,
    }) {
      // Chevron isométrique plein en V inversé / losange sculpté
      final path = Path()
        ..moveTo(cx, topY)
        ..lineTo(cx + halfW, topY + wingDrop)
        ..lineTo(cx, topY + wingDrop * 2)
        ..lineTo(cx - halfW, topY + wingDrop)
        ..close();

      final rect = Rect.fromLTWH(cx - halfW, topY, halfW * 2, wingDrop * 2 + thickness);
      final fillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ).createShader(rect);
      canvas.drawPath(path, fillPaint);
    }

    // 1. Strate inférieure : Fondations Vert Spring profond
    drawChevronLayer(
      topY: h * 0.57,
      halfW: w * 0.31,
      wingDrop: h * 0.125,
      thickness: h * 0.04,
      colors: const [AppColors.brand, AppColors.brandDark],
    );

    // 2. Strate intermédiaire : Progression Vert Spring lumineux
    drawChevronLayer(
      topY: h * 0.43,
      halfW: w * 0.27,
      wingDrop: h * 0.11,
      thickness: h * 0.04,
      colors: const [AppColors.brandBright, AppColors.brand],
    );

    // 3. Sommet : Flamme / Étincelle quotidienne (Orange Vif -> Ambre Or)
    final flameOuter = Path()
      ..moveTo(cx, h * 0.14)
      ..cubicTo(
        cx + w * 0.15,
        h * 0.24,
        cx + w * 0.18,
        h * 0.36,
        cx,
        h * 0.47,
      )
      ..cubicTo(
        cx - w * 0.18,
        h * 0.36,
        cx - w * 0.15,
        h * 0.24,
        cx,
        h * 0.14,
      )
      ..close();

    final flameRect = Rect.fromLTWH(cx - w * 0.18, h * 0.14, w * 0.36, h * 0.33);
    final flamePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          AppColors.flameGold,
          AppColors.streak,
          Color(0xFFEA580C),
        ],
      ).createShader(flameRect);
    canvas.drawPath(flameOuter, flamePaint);

    // Cœur lumineux interne de la flamme
    final flameInner = Path()
      ..moveTo(cx, h * 0.24)
      ..cubicTo(
        cx + w * 0.075,
        h * 0.30,
        cx + w * 0.085,
        h * 0.37,
        cx,
        h * 0.43,
      )
      ..cubicTo(
        cx - w * 0.085,
        h * 0.37,
        cx - w * 0.075,
        h * 0.30,
        cx,
        h * 0.24,
      )
      ..close();

    canvas.drawPath(
      flameInner,
      Paint()..color = const Color(0xFFFEF3C7).withValues(alpha: 0.92),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
