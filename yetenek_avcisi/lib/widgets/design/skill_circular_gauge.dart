import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:yetenek_avcisi/core/theme/scoutiq_theme.dart';
import 'package:yetenek_avcisi/widgets/design/stat_color_scale.dart';

class SkillCircularGauge extends StatelessWidget {
  const SkillCircularGauge({
    super.key,
    required this.label,
    this.value,
    this.size = 52,
    this.strokeWidth = 4,
    this.compact = false,
  });

  final String label;
  final int? value;
  final double size;
  final double strokeWidth;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final score = value;
    final color = StatColorScale.colorFor(score);
    final progress = score != null && score > 0 ? (score / 99).clamp(0.0, 1.0) : 0.0;
    final display = score != null && score > 0 ? '$score' : '—';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CircularProgressIndicator(
                value: progress,
                strokeWidth: strokeWidth,
                backgroundColor: ScoutiqColors.surfaceLight,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
              Text(
                display,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: compact ? 11 : 13,
                  fontWeight: FontWeight.w800,
                  color: score != null && score > 0
                      ? ScoutiqColors.textPrimary
                      : ScoutiqColors.textMuted,
                ),
              ),
            ],
          ),
        ),
        if (!compact) ...[
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: ScoutiqColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}

class SkillGaugeGrid extends StatelessWidget {
  const SkillGaugeGrid({
    super.key,
    required this.stats,
    this.gaugeSize = 48,
  });

  final List<({String label, int? value})> stats;
  final double gaugeSize;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.start,
      children: stats
          .map(
            (s) => SizedBox(
              width: (MediaQuery.sizeOf(context).width - 80) / 3,
              child: SkillCircularGauge(
                label: s.label,
                value: s.value,
                size: gaugeSize,
                compact: gaugeSize < 50,
              ),
            ),
          )
          .toList(),
    );
  }
}
