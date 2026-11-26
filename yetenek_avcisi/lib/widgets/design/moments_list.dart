import 'package:flutter/material.dart';
import 'package:yetenek_avcisi/app_services.dart';
import 'package:yetenek_avcisi/core/theme/scoutiq_theme.dart';
import 'package:yetenek_avcisi/widgets/design/scoutiq_ui.dart';

const _attributeLabels = {
  'pace': 'Hız',
  'finishing': 'Şut',
  'passing': 'Pas',
  'dribbling': 'Dripling',
  'defending': 'Savunma',
  'strength': 'Fizik',
};

const _attributeIcons = {
  'pace': Icons.bolt_rounded,
  'finishing': Icons.sports_soccer_rounded,
  'passing': Icons.swap_horiz_rounded,
  'dribbling': Icons.gesture_rounded,
  'defending': Icons.shield_outlined,
  'strength': Icons.fitness_center_rounded,
};

/// Videodaki zaman damgalı öne çıkan anlar; dokununca o saniyeden oynatır.
class MomentsCard extends StatelessWidget {
  const MomentsCard({super.key, required this.moments, required this.onOpen});

  final List<AnalysisMoment> moments;
  final ValueChanged<AnalysisMoment> onOpen;

  @override
  Widget build(BuildContext context) {
    return ScoutiqCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              children: [
                const Icon(Icons.flag_circle_outlined, size: 20, color: ScoutiqColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Öne çıkan anlar', style: ScoutiqText.title(size: 16)),
                ),
                Text('${moments.length}', style: ScoutiqText.numeric(size: 16, color: ScoutiqColors.textMuted)),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              'Dokun, video o andan başlasın.',
              style: ScoutiqText.body(size: 12.5, color: ScoutiqColors.textMuted),
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < moments.length; i++)
            _MomentRow(
              moment: moments[i],
              last: i == moments.length - 1,
              onTap: () => onOpen(moments[i]),
            ),
        ],
      ),
    );
  }
}

class _MomentRow extends StatelessWidget {
  const _MomentRow({required this.moment, required this.last, required this.onTap});

  final AnalysisMoment moment;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final attr = moment.attribute;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 54,
              padding: const EdgeInsets.symmetric(vertical: 6),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: ScoutiqColors.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                moment.timeLabel,
                style: ScoutiqText.numeric(size: 17, color: ScoutiqColors.primary),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(moment.label, style: ScoutiqText.label(size: 14)),
                  if (attr != null && _attributeLabels[attr] != null) ...[
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(_attributeIcons[attr], size: 13, color: ScoutiqColors.textMuted),
                        const SizedBox(width: 4),
                        Text(
                          _attributeLabels[attr]!,
                          style: ScoutiqText.body(size: 12, color: ScoutiqColors.textMuted),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const Icon(Icons.play_circle_outline_rounded, color: ScoutiqColors.textMuted),
            const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }
}
