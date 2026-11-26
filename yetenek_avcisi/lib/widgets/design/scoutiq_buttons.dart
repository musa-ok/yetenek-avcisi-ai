import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:yetenek_avcisi/core/theme/scoutiq_theme.dart';

/// Birincil eylem: nane gradyanı, hafif ışıma, basınca küçülür.
class ScoutiqPrimaryButton extends StatefulWidget {
  const ScoutiqPrimaryButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.loading = false,
    this.expanded = true,
    this.height = 54,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool loading;
  final bool expanded;
  final double height;

  @override
  State<ScoutiqPrimaryButton> createState() => _ScoutiqPrimaryButtonState();
}

class _ScoutiqPrimaryButtonState extends State<ScoutiqPrimaryButton> {
  bool _pressed = false;

  bool get _enabled => widget.onTap != null && !widget.loading;

  void _setPressed(bool v) {
    if (_pressed != v) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(ScoutiqRadii.button);
    final disabled = widget.onTap == null && !widget.loading;
    final fg = disabled ? ScoutiqColors.textMuted : ScoutiqColors.onPrimary;

    final content = Row(
      mainAxisSize: widget.expanded ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.loading) ...[
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2.2, color: fg),
          ),
          const SizedBox(width: 10),
        ] else if (widget.icon != null) ...[
          Icon(widget.icon, size: 20, color: fg),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ScoutiqText.title(
              size: 15.5,
              color: fg,
              weight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );

    final button = Semantics(
      button: true,
      enabled: _enabled,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _enabled ? (_) => _setPressed(true) : null,
        onTapCancel: () => _setPressed(false),
        onTapUp: (_) => _setPressed(false),
        onTap: _enabled
            ? () {
                HapticFeedback.lightImpact();
                widget.onTap!();
              }
            : null,
        child: AnimatedScale(
          scale: _pressed ? 0.975 : 1,
          duration: const Duration(milliseconds: 110),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: widget.height,
            padding: const EdgeInsets.symmetric(horizontal: 22),
            decoration: BoxDecoration(
              gradient: disabled ? null : ScoutiqGradients.primary,
              color: disabled ? ScoutiqColors.surfaceLight : null,
              borderRadius: radius,
              boxShadow: disabled || widget.loading
                  ? const []
                  : [
                      BoxShadow(
                        color: ScoutiqColors.primary
                            .withValues(alpha: _pressed ? 0.16 : 0.28),
                        blurRadius: 22,
                        offset: const Offset(0, 8),
                      ),
                    ],
            ),
            foregroundDecoration: widget.loading
                ? BoxDecoration(
                    color: ScoutiqColors.background.withValues(alpha: 0.28),
                    borderRadius: radius,
                  )
                : null,
            child: content,
          ),
        ),
      ),
    );

    return widget.expanded
        ? SizedBox(width: double.infinity, child: button)
        : button;
  }
}

/// İkincil eylem: çerçeveli, sakin.
class ScoutiqGhostButton extends StatelessWidget {
  const ScoutiqGhostButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.expanded = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final button = OutlinedButton(
      onPressed: onTap,
      child: Row(
        mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
          Flexible(
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
    return expanded ? SizedBox(width: double.infinity, child: button) : button;
  }
}
