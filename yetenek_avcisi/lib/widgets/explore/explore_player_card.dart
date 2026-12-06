import 'package:flutter/material.dart';
import 'package:yetenek_avcisi/app_services.dart';
import 'package:yetenek_avcisi/core/theme/scoutiq_theme.dart';
import 'package:yetenek_avcisi/core/utils/position_display.dart';
import 'package:yetenek_avcisi/screens/contact/contact_flow.dart';
import 'package:yetenek_avcisi/widgets/design/scoutiq_ui.dart';

/// Keşfet vitrin kartı — 6 skill gauge + OVR.
class ExplorePlayerCard extends StatelessWidget {
  const ExplorePlayerCard({
    super.key,
    required this.player,
    required this.onOpenSheet,
    required this.onQuickContact,
    this.risingBadge = false,
    this.yearsOldLabel,
    this.positionLine,
  });

  final PlayerListItem player;
  final VoidCallback onOpenSheet;
  final VoidCallback onQuickContact;
  final bool risingBadge;
  final String Function(int age)? yearsOldLabel;
  final String Function(String position)? positionLine;

  List<({String label, int? value})> get _stats => [
    (label: 'HIZ', value: player.pac),
    (label: 'ŞUT', value: player.sho),
    (label: 'PAS', value: player.pas),
    (label: 'DRİ', value: player.dri),
    (label: 'DEF', value: player.def),
    (label: 'FİZ', value: player.phy),
  ];

  @override
  Widget build(BuildContext context) {
    final ageText = yearsOldLabel?.call(player.age) ?? '${player.age} yaş';
    final posText =
        isHighlightPositionCompat(analysisVersion: player.analysisVersion)
        ? positionCompatLabel(
            (player.recommendedPosition ?? player.position).trim().isNotEmpty
                ? (player.recommendedPosition ?? player.position)
                : player.position,
          )
        : (positionLine?.call(player.position) ?? player.position);
    final contact = contactActionFor(player);

    return ScoutiqCard(
      onTap: onOpenSheet,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ScoutiqAvatar(
                name: player.name,
                imageUrl: player.profileImageUrl,
                size: 48,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      player.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ScoutiqText.title(size: 16.5),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$posText · $ageText',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ScoutiqText.body(size: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              OvrBadge(ovr: player.scoutInfluencedOvr, size: 50),
            ],
          ),
          if (risingBadge || player.hasCompleteProfile) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (player.hasCompleteProfile)
                  const ScoutiqTag(
                    label: 'Profili tam',
                    icon: Icons.verified_rounded,
                    color: ScoutiqColors.sky,
                    dense: true,
                  ),
                if (risingBadge)
                  const ScoutiqTag(
                    label: 'Son 7 gün yükselen',
                    icon: Icons.trending_up_rounded,
                    color: ScoutiqColors.primary,
                    dense: true,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: ScoutiqColors.border),
            ),
            child: Row(
              children: [
                for (final s in _stats)
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          (s.value ?? 0) > 0 ? '${s.value}' : '—',
                          style: ScoutiqText.numeric(
                            size: 21,
                            color: StatColorScale.colorFor(s.value),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(s.label, style: ScoutiqText.overline(size: 9.5)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (canRequestContact()) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: TextButton.icon(
                onPressed: onQuickContact,
                style: TextButton.styleFrom(
                  backgroundColor: contact.muted
                      ? Colors.white.withValues(alpha: 0.04)
                      : ScoutiqColors.primary.withValues(alpha: 0.10),
                  foregroundColor: contact.muted
                      ? ScoutiqColors.textSecondary
                      : ScoutiqColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: Icon(contact.icon, size: 17),
                label: Text(
                  contact.label,
                  style: ScoutiqText.label(
                    size: 14,
                    color: contact.muted
                        ? ScoutiqColors.textSecondary
                        : ScoutiqColors.primary,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
