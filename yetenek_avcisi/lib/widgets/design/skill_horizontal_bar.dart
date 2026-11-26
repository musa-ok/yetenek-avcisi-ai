import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:yetenek_avcisi/core/theme/scoutiq_theme.dart';
import 'package:yetenek_avcisi/widgets/design/stat_color_scale.dart';

class SkillHorizontalBar extends StatelessWidget {
  const SkillHorizontalBar({
    super.key,
    required this.label,
    this.value,
    this.height = 8,
  });

  final String label;
  final int? value;
  final double height;

  @override
  Widget build(BuildContext context) {
    final score = value;
    final color = StatColorScale.colorFor(score);
    final progress = score != null && score > 0 ? (score / 99).clamp(0.0, 1.0) : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ScoutiqColors.textSecondary,
                ),
              ),
            ),
            Text(
              score != null && score > 0 ? '$score' : '—',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(height),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: height,
            backgroundColor: ScoutiqColors.surfaceLight,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
