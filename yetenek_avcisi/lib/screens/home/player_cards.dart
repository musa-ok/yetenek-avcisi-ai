part of 'package:yetenek_avcisi/main.dart';

class CarouselPlayerCard extends StatelessWidget {
  const CarouselPlayerCard({super.key, required this.player});

  final PlayerListItem player;

  @override
  Widget build(BuildContext context) {
    final l = L10nScope.of(context);
    final position = displayPositionLabel(
      position: player.position,
      recommendedPosition: player.recommendedPosition,
      analysisVersion: player.analysisVersion,
      en: l.en,
    );
    final stats = <({String label, int value})>[
      for (final s in <({String label, int? value})>[
        (label: l.en ? 'PAC' : 'HIZ', value: player.pac),
        (label: l.en ? 'SHO' : 'ŞUT', value: player.sho),
        (label: 'PAS', value: player.pas),
        (label: l.en ? 'DRI' : 'DRİ', value: player.dri),
        (label: 'DEF', value: player.def),
        (label: l.en ? 'PHY' : 'FİZ', value: player.phy),
      ])
        if ((s.value ?? 0) > 0) (label: s.label, value: s.value!),
    ]..sort((a, b) => b.value.compareTo(a.value));
    final top = stats.take(3).toList();

    return SizedBox(
      width: 172,
      child: ScoutiqCard(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PlayerDetailScreen(player: player),
          ),
        ),
        radius: 20,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ScoutiqAvatar(
                  name: player.name,
                  imageUrl: player.profileImageUrl,
                  size: 40,
                ),
                OvrBadge(ovr: player.scoutInfluencedOvr, size: 42),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              player.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ScoutiqText.title(size: 15.5),
            ),
            const SizedBox(height: 3),
            Text(
              '$position · ${l.yearsOld(player.age)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ScoutiqText.body(size: 12.5),
            ),
            const Spacer(),
            if (top.isEmpty)
              Text(
                l.ratingOverall,
                style: ScoutiqText.label(
                  size: 12,
                  color: ScoutiqColors.textMuted,
                ),
              )
            else
              Row(
                children: [
                  for (var i = 0; i < top.length; i++) ...[
                    if (i > 0) const SizedBox(width: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${top[i].value}',
                          style: ScoutiqText.numeric(
                            size: 20,
                            color: StatColorScale.colorFor(top[i].value),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          top[i].label,
                          style: ScoutiqText.overline(size: 9.5),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class DashboardPlayerRow extends StatelessWidget {
  const DashboardPlayerRow({super.key, required this.player, this.rank});

  final PlayerListItem player;
  final int? rank;

  @override
  Widget build(BuildContext context) {
    final l = L10nScope.of(context);

    return ScoutiqCard(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => PlayerDetailScreen(player: player),
        ),
      ),
      radius: 18,
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Row(
        children: [
          if (rank != null) ...[
            SizedBox(
              width: 22,
              child: Text(
                '$rank',
                style: ScoutiqText.numeric(
                  size: 20,
                  color: rank == 1
                      ? ScoutiqColors.gold
                      : ScoutiqColors.textMuted,
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
          ScoutiqAvatar(
            name: player.name,
            imageUrl: player.profileImageUrl,
            size: 42,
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
                  style: ScoutiqText.title(size: 15),
                ),
                const SizedBox(height: 3),
                Text(
                  '${player.position} · ${l.yearsOld(player.age)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ScoutiqText.body(size: 12.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          OvrBadge(ovr: player.overallRating, size: 40),
          const SizedBox(width: 2),
          const Icon(
            Icons.chevron_right_rounded,
            color: ScoutiqColors.textMuted,
            size: 20,
          ),
        ],
      ),
    );
  }
}
