import 'package:flutter/material.dart';
import 'package:yetenek_avcisi/core/theme/scoutiq_theme.dart';

/// Standart yüzey: hafif üst ışıklı zemin, ince çerçeve.
class ScoutiqCard extends StatelessWidget {
  const ScoutiqCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.onTap,
    this.gradient,
    this.color,
    this.borderColor = ScoutiqColors.border,
    this.radius = ScoutiqRadii.card,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Gradient? gradient;
  final Color? color;
  final Color borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    final decoration = BoxDecoration(
      gradient: color == null ? (gradient ?? ScoutiqGradients.card) : null,
      color: color,
      borderRadius: shape,
      border: Border.all(color: borderColor),
    );

    Widget card;
    if (onTap == null) {
      card = DecoratedBox(
        decoration: decoration,
        child: Padding(padding: padding, child: child),
      );
    } else {
      card = Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: shape,
          child: Ink(
            decoration: decoration,
            child: Padding(padding: padding, child: child),
          ),
        ),
      );
    }
    if (margin != null) card = Padding(padding: margin!, child: card);
    return card;
  }
}
