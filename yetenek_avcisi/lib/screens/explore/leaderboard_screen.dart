import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:yetenek_avcisi/app_services.dart';
import 'package:yetenek_avcisi/core/constants/app_constants.dart';
import 'package:yetenek_avcisi/core/theme/scoutiq_theme.dart';
import 'package:yetenek_avcisi/core/utils/share_helper.dart';
import 'package:yetenek_avcisi/main.dart' show PlayerDetailScreen;
import 'package:yetenek_avcisi/services/engagement_api.dart';
import 'package:yetenek_avcisi/widgets/design/scoutiq_ui.dart';

const _gold = Color(0xFFF4C95D);
const _silver = Color(0xFFC9D3E3);
const _bronze = Color(0xFFD99A6C);

Color _medal(int rank) => switch (rank) {
  1 => _gold,
  2 => _silver,
  3 => _bronze,
  _ => ScoutiqColors.textMuted,
};

/// Yaş grubu ve mevkiye göre en yüksek puanlı oyuncular.
class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  static const _ageGroups = [null, 'U15', 'U17', 'U19', 'U21'];
  static const _positions = ['Tum', 'Forvet', 'Orta Saha', 'Defans', 'Kaleci'];

  String? _ageGroup;
  String _position = 'Tum';
  late Future<Leaderboard> _future = _load();
  final _shareKey = GlobalKey();
  final _shareAnchor = GlobalKey();
  bool _sharing = false;

  Future<Leaderboard> _load() =>
      EngagementApi.leaderboard(ageGroup: _ageGroup, position: _position);

  void _reload() => setState(() {
    _future = _load();
  });

  String get _title {
    final parts = [
      _ageGroup ?? 'Tüm yaşlar',
      if (_position != 'Tum') _position,
    ];
    return parts.join(' · ');
  }

  Future<void> _share() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          _shareKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('hazır değil');
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/siralama_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes!.buffer.asUint8List());
      if (!mounted) return;
      await ShareHelper.shareXFiles(
        [XFile(file.path, mimeType: 'image/png')],
        context: context,
        anchorKey: _shareAnchor,
        text: '${AppConstants.appName} sıralaması — $_title',
      );
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('Paylaşılamadı.')));
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _openPlayer(LeaderboardEntry entry) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final detail = await BackendApi.fetchPlayerDetail(entry.playerId);
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PlayerDetailScreen(player: detail.player),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Profil açılamadı.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('Sıralama'),
        actions: [
          IconButton(
            key: _shareAnchor,
            tooltip: 'Paylaş',
            onPressed: _sharing ? null : _share,
            icon: _sharing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.ios_share_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          _PillRow(
            options: [
              for (final g in _ageGroups) (value: g, label: g ?? 'Tüm yaşlar'),
            ],
            selected: _ageGroup,
            onSelect: (g) {
              _ageGroup = g;
              _reload();
            },
          ),
          const SizedBox(height: 8),
          _PillRow(
            options: [
              for (final p in _positions)
                (value: p, label: p == 'Tum' ? 'Tüm mevkiler' : p),
            ],
            selected: _position,
            onSelect: (p) {
              _position = p ?? 'Tum';
              _reload();
            },
          ),
          const SizedBox(height: 20),
          FutureBuilder<Leaderboard>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.only(top: 80),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snap.hasError) {
                return ScoutiqEmptyState(
                  icon: Icons.wifi_off_rounded,
                  title: 'Sıralama yüklenemedi',
                  actionLabel: 'Tekrar dene',
                  onAction: _reload,
                );
              }
              final board = snap.data!;
              if (board.entries.isEmpty) {
                return const ScoutiqEmptyState(
                  icon: Icons.emoji_events_outlined,
                  title: 'Bu grupta henüz oyuncu yok',
                  message:
                      'Filtreleri değiştir ya da ilk sen ol: maç özetini yükle.',
                );
              }
              return RepaintBoundary(
                key: _shareKey,
                child: Container(
                  color: ScoutiqColors.background,
                  padding: const EdgeInsets.only(top: 4, bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(_title, style: ScoutiqText.overline(size: 11.5)),
                      const SizedBox(height: 14),
                      _Podium(
                        entries: board.entries.take(3).toList(),
                        onTap: _openPlayer,
                      ),
                      const SizedBox(height: 18),
                      for (final e in board.entries.skip(3)) ...[
                        _LeaderRow(entry: e, onTap: () => _openPlayer(e)),
                        const SizedBox(height: 8),
                      ],
                      const SizedBox(height: 8),
                      Center(
                        child: Text(
                          '${board.total} oyuncu arasından · ${AppConstants.appName}',
                          style: ScoutiqText.body(
                            size: 12,
                            color: ScoutiqColors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PillRow extends StatelessWidget {
  const _PillRow({
    required this.options,
    required this.selected,
    required this.onSelect,
  });

  final List<({String? value, String label})> options;
  final String? selected;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: options.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final o = options[i];
          final on = o.value == selected;
          return GestureDetector(
            onTap: () => onSelect(o.value),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on
                    ? ScoutiqColors.primary.withValues(alpha: 0.14)
                    : ScoutiqColors.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: on
                      ? ScoutiqColors.primary.withValues(alpha: 0.55)
                      : ScoutiqColors.border,
                ),
              ),
              child: Text(
                o.label,
                style: ScoutiqText.label(
                  size: 13,
                  color: on
                      ? ScoutiqColors.primary
                      : ScoutiqColors.textSecondary,
                  weight: on ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Podium extends StatelessWidget {
  const _Podium({required this.entries, required this.onTap});

  final List<LeaderboardEntry> entries;
  final ValueChanged<LeaderboardEntry> onTap;

  @override
  Widget build(BuildContext context) {
    LeaderboardEntry? at(int rank) {
      for (final e in entries) {
        if (e.rank == rank) return e;
      }
      return null;
    }

    // Klasik kürsü düzeni: 2 – 1 – 3.
    final order = [
      (rank: 2, height: 96.0),
      (rank: 1, height: 128.0),
      (rank: 3, height: 76.0),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final slot in order)
          Expanded(
            child: at(slot.rank) == null
                ? const SizedBox.shrink()
                : _PodiumColumn(
                    entry: at(slot.rank)!,
                    height: slot.height,
                    onTap: () => onTap(at(slot.rank)!),
                  ),
          ),
      ],
    );
  }
}

class _PodiumColumn extends StatelessWidget {
  const _PodiumColumn({
    required this.entry,
    required this.height,
    required this.onTap,
  });

  final LeaderboardEntry entry;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = _medal(entry.rank);
    final first = entry.rank == 1;
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (first)
              const Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Icon(
                  Icons.workspace_premium_rounded,
                  color: _gold,
                  size: 26,
                ),
              ),
            Container(
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: color, width: 2),
                boxShadow: first
                    ? [
                        BoxShadow(
                          color: _gold.withValues(alpha: 0.35),
                          blurRadius: 22,
                        ),
                      ]
                    : null,
              ),
              child: ScoutiqAvatar(
                name: entry.name,
                imageUrl: entry.profileImageUrl,
                size: first ? 68 : 56,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              entry.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: ScoutiqText.title(size: 13.5),
            ),
            const SizedBox(height: 2),
            Text(
              '${entry.position} · ${entry.age}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ScoutiqText.body(size: 11.5),
            ),
            const SizedBox(height: 8),
            Container(
              height: height,
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    color.withValues(alpha: 0.28),
                    color.withValues(alpha: 0.04),
                  ],
                ),
                border: Border(
                  top: BorderSide(
                    color: color.withValues(alpha: 0.6),
                    width: 1.5,
                  ),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${entry.overallRating}',
                    style: ScoutiqText.numeric(
                      size: first ? 38 : 30,
                      color: ScoutiqColors.textPrimary,
                    ),
                  ),
                  Text(
                    '#${entry.rank}',
                    style: ScoutiqText.numeric(
                      size: 15,
                      color: color,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LeaderRow extends StatelessWidget {
  const _LeaderRow({required this.entry, required this.onTap});

  final LeaderboardEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ScoutiqCard(
      onTap: onTap,
      radius: 18,
      padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
      borderColor: entry.isMe
          ? ScoutiqColors.primary.withValues(alpha: 0.5)
          : ScoutiqColors.border,
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '${entry.rank}',
              style: ScoutiqText.numeric(
                size: 20,
                color: ScoutiqColors.textMuted,
              ),
            ),
          ),
          ScoutiqAvatar(
            name: entry.name,
            imageUrl: entry.profileImageUrl,
            size: 40,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        entry.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ScoutiqText.title(size: 14.5),
                      ),
                    ),
                    if (entry.isMe) ...[
                      const SizedBox(width: 6),
                      const ScoutiqTag(
                        label: 'Sen',
                        color: ScoutiqColors.primary,
                        dense: true,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    entry.position,
                    '${entry.age} yaş',
                    if (entry.city != null) entry.city!,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ScoutiqText.body(size: 12),
                ),
              ],
            ),
          ),
          if (entry.rising)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Icon(
                Icons.trending_up_rounded,
                size: 18,
                color: ScoutiqColors.primary,
              ),
            ),
          OvrBadge(ovr: entry.overallRating, size: 40),
        ],
      ),
    );
  }
}
