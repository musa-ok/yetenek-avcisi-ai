import 'package:flutter/material.dart';
import 'package:yetenek_avcisi/core/theme/scoutiq_theme.dart';

/// Puanın kaynağı: yalnızca AI tahmini mi, yoksa scout puanlarıyla birleşik mi.
class CombinedOvrStrip extends StatelessWidget {
  const CombinedOvrStrip({
    super.key,
    required this.aiOvr,
    required this.displayOvr,
    this.communityOvr,
    this.scoutCount = 0,
  });

  final int aiOvr;
  final int displayOvr;
  final int? communityOvr;
  final int scoutCount;

  @override
  Widget build(BuildContext context) {
    final hasCommunity = scoutCount > 0 && communityOvr != null;

    if (!hasCommunity) {
      return Row(
        children: [
          const Icon(
            Icons.auto_awesome_rounded,
            size: 14,
            color: ScoutiqColors.textMuted,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'AI tahmini · henüz scout puanı yok',
              style: ScoutiqText.body(
                size: 12.5,
                color: ScoutiqColors.textMuted,
              ),
            ),
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
      decoration: BoxDecoration(
        color: ScoutiqColors.surface,
        borderRadius: BorderRadius.circular(ScoutiqRadii.tile),
        border: Border.all(color: ScoutiqColors.border),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            _cell('AI', aiOvr, ScoutiqColors.sky),
            const VerticalDivider(width: 1),
            _cell(
              'Scout ($scoutCount)',
              communityOvr!,
              ScoutiqColors.gold,
            ),
            const VerticalDivider(width: 1),
            _cell('Birleşik', displayOvr, ScoutiqColors.primary),
          ],
        ),
      ),
    );
  }

  Widget _cell(String label, int value, Color color) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$value', style: ScoutiqText.numeric(size: 24, color: color)),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ScoutiqText.body(size: 11.5),
          ),
        ],
      ),
    );
  }
}
