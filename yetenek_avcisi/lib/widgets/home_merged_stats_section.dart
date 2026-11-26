import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/theme/scoutiq_theme.dart';
import '../core/utils/fifa_share_image.dart';
import '../core/utils/fifa_six_stats.dart';
import '../core/utils/share_helper.dart';
import 'design/scoutiq_ui.dart';
import 'home_merged_stats_labels.dart';

/// Ana sayfa — birleştirilmiş güncel 6 stat + hero OVR + paylaşım.
class HomeMergedStatsSection extends StatefulWidget {
  const HomeMergedStatsSection({
    super.key,
    required this.merged,
    required this.labels,
    required this.playerName,
    this.recentOvrTrend = const [],
    this.onOpenDevelopment,
  });

  final MergedLatestSixStats merged;
  final HomeMergedStatsLabels labels;
  final String playerName;
  final List<int> recentOvrTrend;
  final VoidCallback? onOpenDevelopment;

  @override
  State<HomeMergedStatsSection> createState() => _HomeMergedStatsSectionState();
}

class _HomeMergedStatsSectionState extends State<HomeMergedStatsSection> {
  final GlobalKey _shareKey = GlobalKey();
  final GlobalKey _shareAnchorKey = GlobalKey();
  bool _sharing = false;

  Future<void> _shareStats() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final ctx = _shareKey.currentContext;
      if (ctx == null) throw Exception('Kart hazır değil');
      final boundary = ctx.findRenderObject() as RenderRepaintBoundary;
      await WidgetsBinding.instance.endOfFrame;
      final image = await boundary.toImage(pixelRatio: 3);
      final byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) throw Exception('Görsel oluşturulamadı');
      var png = byteData.buffer.asUint8List();
      png = await FifaShareImage.addWatermark(png);

      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/home_stats_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(png);

      final m = widget.merged;
      final lab = widget.labels;
      final lines = <String>[
        '🎮 ${widget.playerName}',
        '${lab.ratingOverall}: ${m.displayOverall}',
        '${lab.statPace}: ${m.displayStat(m.pace)}',
        '${lab.statShooting}: ${m.displayStat(m.finishing)}',
        '${lab.statPassing}: ${m.displayStat(m.passing)}',
        '${lab.statDribbling}: ${m.displayStat(m.dribbling)}',
        '${lab.statDefending}: ${m.displayStat(m.defending)}',
        '${lab.statPhysical}: ${m.displayStat(m.strength)}',
        lab.appName,
      ];
      final pid = m.latestAnalysisPlayerId;
      if (pid != null && pid > 0) {
        lines.add('yetenekavcisi://player/$pid');
      }

      await ShareHelper.shareXFiles(
        [XFile(file.path, mimeType: 'image/png')],
        text: lines.join('\n'),
        context: context,
        anchorKey: _shareAnchorKey,
      );
    } catch (e) {
      messenger?.showSnackBar(
        SnackBar(content: Text('${widget.labels.shareFailed}: $e')),
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.merged;
    final lab = widget.labels;
    final hasOvr = m.overallRating > 0;
    final ovrColor = hasOvr
        ? StatColorScale.colorFor(m.overallRating)
        : ScoutiqColors.textMuted;

    final cells = <({String label, int? value})>[
      (label: lab.statPace, value: m.pace),
      (label: lab.statShooting, value: m.finishing),
      (label: lab.statPassing, value: m.passing),
      (label: lab.statDribbling, value: m.dribbling),
      (label: lab.statDefending, value: m.defending),
      (label: lab.statPhysical, value: m.strength),
    ];
    final radarStats = <({String label, int? value})>[
      for (final c in cells) (label: _shortLabel(c.label), value: c.value),
    ];
    final delta = m.ovrDelta7d;
    final trend = widget.recentOvrTrend;

    if (!hasOvr && !m.hasMeasurableStats) {
      return ScoutiqCard(
        padding: EdgeInsets.zero,
        child: SizedBox(
          width: double.infinity,
          child: ScoutiqEmptyState(
            compact: true,
            icon: Icons.insights_rounded,
            title: lab.sectionTitle,
            message: lab.myStatsEmptyHint,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RepaintBoundary(
          key: _shareKey,
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            decoration: BoxDecoration(
              gradient: ScoutiqGradients.hero,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: ScoutiqColors.primary.withValues(alpha: 0.18),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        lab.sectionTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ScoutiqText.label(
                          size: 13,
                          color: ScoutiqColors.textSecondary,
                        ),
                      ),
                    ),
                    if ((m.latestPosition ?? '').trim().isNotEmpty)
                      ScoutiqTag(
                        label: m.latestPosition!.trim(),
                        color: ScoutiqColors.primary,
                        dense: true,
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              m.displayOverall,
                              style: ScoutiqText.numeric(
                                size: 92,
                                color: ovrColor,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            lab.ratingOverall,
                            style: ScoutiqText.title(size: 15),
                          ),
                          if (delta != null && delta > 0) ...[
                            const SizedBox(height: 10),
                            ScoutiqTag(
                              label: lab.ovrRise7d(delta),
                              icon: Icons.trending_up_rounded,
                              color: ScoutiqColors.primary,
                              dense: true,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatRadar(stats: radarStats, size: 164),
                  ],
                ),
                const SizedBox(height: 18),
                LayoutBuilder(
                  builder: (context, c) {
                    const gap = 8.0;
                    final w = (c.maxWidth - gap * 2) / 3;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final s in cells)
                          SizedBox(
                            width: w,
                            child: ScoutiqStatCell(label: s.label, value: s.value),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        if (!m.hasMeasurableStats) ...[
          const SizedBox(height: 12),
          Text(
            lab.myStatsEmptyHint,
            style: ScoutiqText.body(size: 13.5),
          ),
        ],
        const SizedBox(height: 10),
        Row(
          children: [
            if (trend.length >= 2)
              Expanded(
                child: _TrendStrip(
                  values: trend,
                  onTap: widget.onOpenDevelopment,
                ),
              )
            else
              const Spacer(),
            const SizedBox(width: 10),
            SizedBox(
              key: _shareAnchorKey,
              child: _sharing
                  ? const SizedBox(
                      width: 44,
                      height: 44,
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : ScoutiqIconButton(
                      icon: Icons.ios_share_rounded,
                      tooltip: lab.shareStats,
                      onTap: _shareStats,
                    ),
            ),
          ],
        ),
      ],
    );
  }

  /// Radar köşe etiketi — ilk üç harf.
  static String _shortLabel(String label) {
    final t = label.trim();
    final short = t.characters.take(3).toString();
    return short
        .replaceAll('i', 'İ')
        .replaceAll('ı', 'I')
        .toUpperCase();
  }
}

/// Son oturumların OVR seyri — dokununca gelişim ekranı.
class _TrendStrip extends StatelessWidget {
  const _TrendStrip({required this.values, this.onTap});

  final List<int> values;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final up = values.last >= values.first;
    final color = up ? ScoutiqColors.primary : ScoutiqColors.warning;
    return Material(
      color: ScoutiqColors.surface,
      shape: StadiumBorder(side: const BorderSide(color: ScoutiqColors.border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                Icon(
                  up ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                  size: 18,
                  color: color,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    values.join('  →  '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ScoutiqText.numeric(
                      size: 18,
                      color: ScoutiqColors.textPrimary,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
                if (onTap != null) ...[
                  Text(
                    'Gelişim',
                    style: ScoutiqText.label(size: 13, color: color),
                  ),
                  Icon(Icons.chevron_right_rounded, size: 18, color: color),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
