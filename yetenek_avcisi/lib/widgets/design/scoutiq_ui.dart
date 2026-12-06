import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:yetenek_avcisi/core/theme/scoutiq_theme.dart';
import 'package:yetenek_avcisi/demo/demo_backend.dart' show demoAssetFor;
import 'package:yetenek_avcisi/widgets/design/stat_color_scale.dart';

export 'package:yetenek_avcisi/widgets/design/scoutiq_buttons.dart';
export 'package:yetenek_avcisi/widgets/design/scoutiq_card.dart';
export 'package:yetenek_avcisi/widgets/design/stat_color_scale.dart';

/// Sayfa zemini: üst köşeden süzülen marka ışığı.
class ScoutiqBackdrop extends StatelessWidget {
  const ScoutiqBackdrop({super.key, required this.child, this.intensity = 1.0});

  final Widget child;
  final double intensity;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: ScoutiqColors.background,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -220,
            left: -160,
            child: _Glow(
              size: 520,
              color: ScoutiqColors.primary.withValues(alpha: 0.17 * intensity),
            ),
          ),
          Positioned(
            top: 60,
            right: -260,
            child: _Glow(
              size: 480,
              color: ScoutiqColors.secondary.withValues(alpha: 0.09 * intensity),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}

/// Başlık çubuklarındaki yuvarlak ikon düğmesi.
class ScoutiqIconButton extends StatelessWidget {
  const ScoutiqIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.size = 44,
    this.showDot = false,
    this.color = ScoutiqColors.textPrimary,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final double size;
  final bool showDot;
  final Color color;

  @override
  Widget build(BuildContext context) {
    Widget button = Material(
      color: ScoutiqColors.surface,
      shape: const CircleBorder(side: BorderSide(color: ScoutiqColors.border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(icon, size: size * 0.48, color: color),
              if (showDot)
                Positioned(
                  top: size * 0.24,
                  right: size * 0.26,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: ScoutiqColors.primary,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: ScoutiqColors.surface,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (tooltip != null) {
      button = Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}

/// Bölüm başlığı: solda başlık (+ adet), sağda isteğe bağlı eylem.
class ScoutiqSectionHeader extends StatelessWidget {
  const ScoutiqSectionHeader({
    super.key,
    required this.title,
    this.count,
    this.actionLabel,
    this.onAction,
    this.trailing,
  });

  final String title;
  final String? count;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ScoutiqText.title(size: 19, weight: FontWeight.w800),
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: ScoutiqColors.surfaceLight,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    count!,
                    style: ScoutiqText.numeric(
                      size: 14,
                      color: ScoutiqColors.textSecondary,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) trailing!,
        if (trailing == null && actionLabel != null && onAction != null)
          InkWell(
            onTap: onAction,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    actionLabel!,
                    style: ScoutiqText.label(
                      size: 13,
                      color: ScoutiqColors.primary,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: ScoutiqColors.primary,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Küçük hap etiket (mevki, rol, durum).
class ScoutiqTag extends StatelessWidget {
  const ScoutiqTag({
    super.key,
    required this.label,
    this.icon,
    this.color = ScoutiqColors.textSecondary,
    this.dense = false,
  });

  final String label;
  final IconData? icon;
  final Color color;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 8 : 10,
        vertical: dense ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: dense ? 12 : 14, color: color),
            SizedBox(width: dense ? 4 : 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ScoutiqText.label(size: dense ? 11 : 12, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// Baş harfli (veya fotoğraflı) avatar.
class ScoutiqAvatar extends StatelessWidget {
  const ScoutiqAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.size = 44,
    this.ring = false,
  });

  final String name;
  final String? imageUrl;
  final double size;
  final bool ring;

  static String initialsOf(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    final first = parts.first.characters.first;
    if (parts.length == 1) return first.toUpperCase();
    return (first + parts.last.characters.first).toUpperCase();
  }

  Widget _fallback() {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1B4A39), Color(0xFF152233)],
        ),
      ),
      child: Text(
        initialsOf(name),
        style: ScoutiqText.title(
          size: size * 0.36,
          color: ScoutiqColors.primaryBright,
          weight: FontWeight.w800,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    Widget inner;
    if (url == null || url.isEmpty) {
      inner = _fallback();
    } else if (demoAssetFor(url) case final String asset) {
      inner = Image.asset(
        asset,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallback(),
      );
    } else if (url.startsWith('http')) {
      inner = Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallback(),
      );
    } else {
      inner = Image.file(
        File(url),
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallback(),
      );
    }
    inner = ClipOval(child: inner);
    if (!ring) return inner;
    return Container(
      padding: const EdgeInsets.all(2.5),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: ScoutiqGradients.primary,
      ),
      child: Container(
        padding: const EdgeInsets.all(2.5),
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: ScoutiqColors.background,
        ),
        child: inner,
      ),
    );
  }
}

/// Genel puan rozeti — renk skora göre değişir.
class OvrBadge extends StatelessWidget {
  const OvrBadge({super.key, required this.ovr, this.size = 44});

  final int ovr;
  final double size;

  @override
  Widget build(BuildContext context) {
    final has = ovr > 0;
    final color = has ? StatColorScale.colorFor(ovr) : ScoutiqColors.textMuted;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(size * 0.3),
        border: Border.all(color: color.withValues(alpha: 0.38)),
      ),
      child: Text(
        has ? '$ovr' : '—',
        style: ScoutiqText.numeric(size: size * 0.5, color: color),
      ),
    );
  }
}

/// Büyük halka gösterge (hero OVR).
class OvrDial extends StatelessWidget {
  const OvrDial({
    super.key,
    required this.value,
    this.size = 132,
    this.label = 'OVR',
    this.strokeWidth = 9,
  });

  final int? value;
  final double size;
  final String label;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final v = value ?? 0;
    final has = v > 0;
    final color = has ? StatColorScale.colorFor(v) : ScoutiqColors.textMuted;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: has ? (v / 99).clamp(0.0, 1.0) : 0),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) {
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _DialPainter(
              progress: t,
              color: color,
              strokeWidth: strokeWidth,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    has ? '$v' : '—',
                    style: ScoutiqText.numeric(
                      size: size * 0.4,
                      color: has ? ScoutiqColors.textPrimary : color,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(label, style: ScoutiqText.overline(size: 10)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DialPainter extends CustomPainter {
  _DialPainter({
    required this.progress,
    required this.color,
    required this.strokeWidth,
  });

  final double progress;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(strokeWidth / 2);
    const start = math.pi * 0.75;
    const sweepMax = math.pi * 1.5;

    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = ScoutiqColors.surfaceLight;
    canvas.drawArc(arcRect, start, sweepMax, false, track);

    if (progress <= 0) return;
    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    canvas.drawArc(arcRect, start, sweepMax * progress, false, glow);

    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..shader = ui.Gradient.linear(
        rect.bottomLeft,
        rect.topRight,
        [color.withValues(alpha: 0.75), color],
      );
    canvas.drawArc(arcRect, start, sweepMax * progress, false, arc);
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.progress != progress || old.color != color;
}

/// Altı özellik için altıgen radar grafiği.
class StatRadar extends StatelessWidget {
  const StatRadar({
    super.key,
    required this.stats,
    this.size = 150,
    this.color = ScoutiqColors.primary,
    this.showLabels = true,
    this.compare,
    this.compareColor = ScoutiqColors.warning,
  });

  /// Sıra saat yönünde, tepe noktasından başlar.
  final List<({String label, int? value})> stats;
  final double size;
  final Color color;
  final bool showLabels;

  /// İkinci oyuncu (karşılaştırma); aynı sırada değerler.
  final List<int?>? compare;
  final Color compareColor;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RadarPainter(
            stats: stats,
            t: t,
            color: color,
            showLabels: showLabels,
            compare: compare,
            compareColor: compareColor,
            labelStyle: ScoutiqText.overline(
              size: 9.5,
              color: ScoutiqColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  _RadarPainter({
    required this.stats,
    required this.t,
    required this.color,
    required this.showLabels,
    required this.labelStyle,
    this.compare,
    this.compareColor = ScoutiqColors.warning,
  });

  final List<({String label, int? value})> stats;
  final double t;
  final Color color;
  final bool showLabels;
  final TextStyle labelStyle;
  final List<int?>? compare;
  final Color compareColor;

  void _drawShape(
    Canvas canvas,
    Offset center,
    double radius,
    List<int?> values,
    Color c,
    Offset Function(int, double) point,
  ) {
    final n = values.length;
    final shape = Path();
    final pts = <Offset>[];
    for (var i = 0; i < n; i++) {
      final v = ((values[i] ?? 0) / 99).clamp(0.0, 1.0);
      final p = point(i, radius * math.max(v, 0.08) * t);
      pts.add(p);
      i == 0 ? shape.moveTo(p.dx, p.dy) : shape.lineTo(p.dx, p.dy);
    }
    shape.close();
    canvas.drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.fill
        ..shader = ui.Gradient.radial(
          center,
          radius,
          [c.withValues(alpha: 0.10), c.withValues(alpha: 0.30)],
        ),
    );
    canvas.drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..color = c,
    );
    final dot = Paint()..color = c;
    for (final p in pts) {
      canvas.drawCircle(p, 2.6, dot);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final n = stats.length;
    if (n < 3) return;
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - (showLabels ? 18 : 2);

    Offset point(int i, double r) {
      final a = -math.pi / 2 + (2 * math.pi * i / n);
      return center + Offset(math.cos(a), math.sin(a)) * r;
    }

    final grid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.09);
    for (final f in const [0.34, 0.67, 1.0]) {
      final path = Path();
      for (var i = 0; i < n; i++) {
        final p = point(i, radius * f);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      path.close();
      canvas.drawPath(path, grid);
    }
    for (var i = 0; i < n; i++) {
      canvas.drawLine(center, point(i, radius), grid);
    }

    final second = compare;
    if (second != null && second.length == n && second.any((v) => (v ?? 0) > 0)) {
      _drawShape(canvas, center, radius, second, compareColor, point);
    }
    if (stats.any((s) => (s.value ?? 0) > 0)) {
      _drawShape(
        canvas,
        center,
        radius,
        [for (final s in stats) s.value],
        color,
        point,
      );
    }

    if (!showLabels) return;
    for (var i = 0; i < n; i++) {
      final tp = TextPainter(
        text: TextSpan(text: stats[i].label, style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      final p = point(i, radius + 11);
      tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_RadarPainter old) =>
      old.t != t ||
      old.stats != stats ||
      old.color != color ||
      old.compare != compare;
}

/// Tek satır yetenek çubuğu: etiket · çubuk · değer.
class ScoutiqStatRow extends StatelessWidget {
  const ScoutiqStatRow({
    super.key,
    required this.label,
    required this.value,
    this.labelWidth = 74,
  });

  final String label;
  final int? value;
  final double labelWidth;

  @override
  Widget build(BuildContext context) {
    final v = value ?? 0;
    final has = v > 0;
    final color = StatColorScale.colorFor(value);
    return Row(
      children: [
        SizedBox(
          width: labelWidth,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ScoutiqText.label(
              size: 12.5,
              color: ScoutiqColors.textSecondary,
              weight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: has ? (v / 99).clamp(0.0, 1.0) : 0),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, t, _) => ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: SizedBox(
                height: 6,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const ColoredBox(color: ScoutiqColors.surfaceLight),
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: t,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(99),
                          gradient: LinearGradient(
                            colors: [color.withValues(alpha: 0.55), color],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        SizedBox(
          width: 34,
          child: Text(
            has ? '$v' : '—',
            textAlign: TextAlign.right,
            style: ScoutiqText.numeric(
              size: 18,
              color: has ? ScoutiqColors.textPrimary : ScoutiqColors.textMuted,
            ),
          ),
        ),
      ],
    );
  }
}

/// Tek özellik hücresi: etiket, büyük rakam, ince seviye çizgisi.
class ScoutiqStatCell extends StatelessWidget {
  const ScoutiqStatCell({super.key, required this.label, required this.value});

  final String label;
  final int? value;

  @override
  Widget build(BuildContext context) {
    final v = value ?? 0;
    final has = v > 0;
    final color = StatColorScale.colorFor(value);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ScoutiqColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ScoutiqText.label(
              size: 11.5,
              color: ScoutiqColors.textSecondary,
              weight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            has ? '$v' : '—',
            style: ScoutiqText.numeric(
              size: 28,
              color: has ? ScoutiqColors.textPrimary : ScoutiqColors.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: SizedBox(
              height: 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const ColoredBox(color: ScoutiqColors.surfaceHigh),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: has ? (v / 99).clamp(0.0, 1.0) : 0,
                    child: ColoredBox(color: color),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Boş / hata durumu.
class ScoutiqEmptyState extends StatelessWidget {
  const ScoutiqEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: 24,
        vertical: compact ? 16 : 32,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: compact ? 48 : 64,
            height: compact ? 48 : 64,
            decoration: BoxDecoration(
              color: ScoutiqColors.surfaceLight,
              shape: BoxShape.circle,
              border: Border.all(color: ScoutiqColors.border),
            ),
            child: Icon(
              icon,
              color: ScoutiqColors.textSecondary,
              size: compact ? 22 : 28,
            ),
          ),
          SizedBox(height: compact ? 10 : 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: ScoutiqText.title(size: compact ? 14.5 : 17),
          ),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: ScoutiqText.body(size: 13.5),
            ),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

class ScoutiqNavItem {
  const ScoutiqNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

/// Yüzen cam alt gezinme çubuğu. `Scaffold.extendBody: true` ile kullanın.
class ScoutiqBottomNav extends StatelessWidget {
  const ScoutiqBottomNav({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  final List<ScoutiqNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  /// İçeriğin çubuğun altında kalmaması için liste sonuna eklenecek boşluk.
  static const double contentInset = 96;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, math.max(bottom, 14)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: ScoutiqColors.surface.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: ScoutiqColors.borderStrong),
            ),
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    flex: i == currentIndex ? 14 : 10,
                    child: _NavButton(
                      item: items[i],
                      selected: i == currentIndex,
                      onTap: () {
                        if (i != currentIndex) HapticFeedback.selectionClick();
                        onTap(i);
                      },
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

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final ScoutiqNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            height: 46,
            padding: EdgeInsets.symmetric(horizontal: selected ? 14 : 10),
            decoration: BoxDecoration(
              color: selected
                  ? ScoutiqColors.primary.withValues(alpha: 0.14)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  selected ? item.activeIcon : item.icon,
                  size: 23,
                  color: selected
                      ? ScoutiqColors.primary
                      : ScoutiqColors.textMuted,
                ),
                if (selected) ...[
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ScoutiqText.label(
                        size: 13,
                        color: ScoutiqColors.primary,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Sekme sayfalarının büyük başlığı.
class ScoutiqPageTitle extends StatelessWidget {
  const ScoutiqPageTitle({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: ScoutiqText.display(size: 30)),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(subtitle!, style: ScoutiqText.body(size: 14)),
              ],
            ],
          ),
        ),
        for (var i = 0; i < actions.length; i++) ...[
          const SizedBox(width: 10),
          actions[i],
        ],
      ],
    );
  }
}

/// İkon rozetli eylem karosu (ana sayfa hızlı eylemler).
class ScoutiqActionTile extends StatelessWidget {
  const ScoutiqActionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.color = ScoutiqColors.primary,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(ScoutiqRadii.tile + 2);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: ScoutiqGradients.card,
            borderRadius: radius,
            border: Border.all(color: ScoutiqColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: color, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ScoutiqText.title(size: 14.5),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ScoutiqText.body(size: 12),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
