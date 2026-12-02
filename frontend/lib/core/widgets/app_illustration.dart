import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_animations.dart';
import '../theme/app_colors.dart';
import '../theme/app_shadows.dart';

enum IllustrationTone { primary, warning, danger, success }

/// A minimal vector-style illustration built from shapes and icons (no images, no network):
/// soft concentric rings, a white medallion with the main icon, a small accent badge and a few
/// floating dots. It fades/scales in once and then floats gently (still with reduced motion).
class AppIllustration extends StatefulWidget {
  const AppIllustration({super.key, required this.icon, this.accentIcon, this.tone = IllustrationTone.primary, this.size = 176});

  final IconData icon;
  final IconData? accentIcon;
  final IllustrationTone tone;
  final double size;

  @override
  State<AppIllustration> createState() => _AppIllustrationState();
}

class _AppIllustrationState extends State<AppIllustration> with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(vsync: this, duration: AppAnimations.floatLoop);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppAnimations.reduced(context)) {
      _float.stop();
    } else if (!_float.isAnimating) {
      _float.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  (Color soft, Color medium, Color strong) get _palette => switch (widget.tone) {
        IllustrationTone.primary => (AppColors.primarySoft, AppColors.primarySoftBorder, AppColors.primary),
        IllustrationTone.warning => (AppColors.warningSoft, AppColors.warning.withValues(alpha: 0.25), AppColors.warning),
        IllustrationTone.danger => (AppColors.errorSoft, AppColors.errorBorder, AppColors.error),
        IllustrationTone.success => (AppColors.successSoft, AppColors.successBorder, AppColors.success),
      };

  @override
  Widget build(BuildContext context) {
    final (soft, medium, strong) = _palette;
    final s = widget.size;

    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: AppAnimations.of(context, AppAnimations.entrance),
        curve: AppAnimations.emphasized,
        builder: (context, enter, child) => Opacity(opacity: enter, child: Transform.scale(scale: 0.9 + 0.1 * enter, child: child)),
        child: AnimatedBuilder(
          animation: _float,
          builder: (context, _) {
            final dy = (Curves.easeInOut.transform(_float.value) - 0.5) * 8;
            return SizedBox(
              width: s,
              height: s,
              child: Stack(alignment: Alignment.center, children: [
                CustomPaint(size: Size.square(s), painter: _RingsPainter(soft: soft, medium: medium)),
                Transform.translate(
                  offset: Offset(0, dy),
                  child: Container(
                    width: s * 0.5,
                    height: s * 0.5,
                    decoration: BoxDecoration(color: AppColors.surface, shape: BoxShape.circle, boxShadow: AppShadows.hover),
                    child: Icon(widget.icon, size: s * 0.24, color: strong),
                  ),
                ),
                if (widget.accentIcon != null)
                  Positioned(
                    right: s * 0.2,
                    bottom: s * 0.2 - dy * 0.6,
                    child: Container(
                      width: s * 0.22,
                      height: s * 0.22,
                      decoration: BoxDecoration(color: strong, shape: BoxShape.circle, border: Border.all(color: AppColors.surface, width: 3)),
                      child: Icon(widget.accentIcon, size: s * 0.11, color: AppColors.textOnPrimary),
                    ),
                  ),
                Positioned(left: s * 0.12, top: s * 0.28 + dy * 0.5, child: _Dot(color: medium, size: s * 0.05)),
                Positioned(right: s * 0.1, top: s * 0.2 - dy * 0.4, child: _Dot(color: soft, size: s * 0.07, ring: medium)),
                Positioned(left: s * 0.2, bottom: s * 0.18 - dy * 0.3, child: _Dot(color: soft, size: s * 0.045, ring: medium)),
              ]),
            );
          },
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color, required this.size, this.ring});

  final Color color;
  final double size;
  final Color? ring;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: ring == null ? null : Border.all(color: ring!)),
      );
}

class _RingsPainter extends CustomPainter {
  _RingsPainter({required this.soft, required this.medium});

  final Color soft;
  final Color medium;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.drawCircle(c, r, Paint()..color = soft.withValues(alpha: 0.55));
    canvas.drawCircle(c, r * 0.78, Paint()..color = soft);
    canvas.drawCircle(c, r * 0.78, Paint()..color = medium..style = PaintingStyle.stroke..strokeWidth = 1);
    // Four tiny sparks around the outer ring.
    final spark = Paint()..color = medium..strokeWidth = 2..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final a = math.pi / 4 + i * math.pi / 2;
      final p1 = c + Offset(math.cos(a), math.sin(a)) * (r * 0.92);
      final p2 = c + Offset(math.cos(a), math.sin(a)) * (r * 0.98);
      canvas.drawLine(p1, p2, spark);
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.soft != soft || old.medium != medium;
}
