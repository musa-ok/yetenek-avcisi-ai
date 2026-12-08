import 'package:yetenek_avcisi/widgets/design/scoutiq_ui.dart';
import 'package:yetenek_avcisi/core/theme/scoutiq_theme.dart';
import 'package:flutter/material.dart';
import 'package:yetenek_avcisi/app_services.dart';
import 'package:yetenek_avcisi/core/utils/fifa_six_stats.dart';
import 'package:yetenek_avcisi/services/multi_upload_service.dart';

const _card = Color(0xFF10161F);
const _green = Color(0xFF00E88A);

class PlayerCompareScreen extends StatefulWidget {
  const PlayerCompareScreen({
    super.key,
    this.playerA,
    this.playerB,
    this.allPlayers = const [],
  });

  final PlayerListItem? playerA;
  final PlayerListItem? playerB;
  final List<PlayerListItem> allPlayers;

  @override
  State<PlayerCompareScreen> createState() => _PlayerCompareScreenState();
}

class _PlayerCompareScreenState extends State<PlayerCompareScreen> {
  PlayerListItem? _a;
  PlayerListItem? _b;
  Map<String, dynamic>? _data;
  bool _loading = false;
  bool _loadingCandidates = false;
  String? _error;
  List<PlayerListItem> _candidatePool = const [];
  Set<String> _mineKeys = const {};
  bool _onlyMineA = false;
  bool _onlyMineB = false;
  Future<void>? _candidatesFuture;

  @override
  void initState() {
    super.initState();
    _a = widget.playerA;
    _b = widget.playerB;
    _candidatePool = List<PlayerListItem>.from(widget.allPlayers);
    _loadingCandidates = true;
    _candidatesFuture = _loadCandidates();
    if (_a != null && _b != null) _load();
  }

  bool get _isScout =>
      (currentUserNotifier.value?.role ?? '').trim().toLowerCase() == 'scout';

  String _playerKey(PlayerListItem p) => '${p.source}:${p.id}';
  bool _isSameAnalysis(PlayerListItem x, PlayerListItem y) =>
      _playerKey(x) == _playerKey(y);

  Future<void> _showSameAnalysisAlert(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _card,
        title: const Text(
          'Aynı analiz',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        content: const Text(
          'Karşılaştırmak için farklı bir analiz veya oyuncu seçin.',
          style: TextStyle(color: Colors.white70, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text(
              'Tamam',
              style: TextStyle(
                color: _green,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
  DateTime _sortDate(PlayerListItem p) {
    final raw = p.updatedAt;
    if (raw == null || raw.trim().isEmpty) {
      return DateTime.fromMillisecondsSinceEpoch(0);
    }
    return DateTime.tryParse(raw) ?? DateTime.fromMillisecondsSinceEpoch(0);
  }

  String _fmtDate(PlayerListItem p) {
    final dt = _sortDate(p);
    if (dt.millisecondsSinceEpoch == 0) return '-';
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d.$m.${dt.year}';
  }

  String _metaLine(PlayerListItem p) =>
      '${p.position} • AI OVR ${p.fifaCardOvr} • ${_fmtDate(p)}';

  static bool _hasPublicReport(PlayerListItem p) {
    final r = p.aiScoutReport;
    return r != null && r.trim().isNotEmpty && r != 'Rapor oluşturulamadı';
  }

  /// Havuzu ekran kendisi doldurur. Çağıran ekranın listesi henüz gelmemiş
  /// olabilir (ör. sunucu uyanırken ana sayfadan hemen açılınca); yalnızca ona
  /// güvenince seçim listesi boş kalıyordu.
  Future<void> _loadCandidates() async {
    final results = await Future.wait([
      _fetchDiscoverPool(),
      _fetchOwnAnalyses(),
    ]);
    if (!mounted) return;
    final discover = results[0];
    final mine = results[1];
    final merged = <String, PlayerListItem>{};
    for (final p in [..._candidatePool, ...discover, ...mine]) {
      merged[_playerKey(p)] = p;
    }
    setState(() {
      _candidatePool = merged.values.toList();
      _mineKeys = mine.map(_playerKey).toSet();
      _loadingCandidates = false;
    });
  }

  Future<List<PlayerListItem>> _fetchDiscoverPool() async {
    try {
      final players = await BackendApi.fetchPlayers();
      return players.where(_hasPublicReport).toList();
    } catch (_) {
      // Liste alınamazsa çağıranın verdiği havuzla devam edilir.
      return const [];
    }
  }

  Future<List<PlayerListItem>> _fetchOwnAnalyses() async {
    try {
      final mine = await MultiUploadService.listMyAnalyses();
      return mine
          .where((p) => p.isComplete)
          .map(
            (p) => PlayerListItem.fromJson({
              'id': p.id,
              'user_id': p.userId,
              'name': p.name,
              'age': p.age,
              'position': p.position,
              'overall_rating': p.overallRating,
              'ai_scout_report': p.aiSummaryReport,
              'source': 'multivideo',
              'skill_scores': p.skillScores,
              'slot_breakdown': p.slotBreakdown,
              'analysis_version': p.analysisVersion,
              'pace': p.pace,
              'finishing': p.finishing,
              'passing': p.passing,
              'dribbling': p.dribbling,
              'defending': p.defending,
              'strength': p.strength,
              'physical_attributes': p.physicalAttributes,
              'updated_at': p.updatedAt,
            }),
          )
          .toList();
    } catch (_) {
      // Compare ekranı, "kendi analizlerini ekleyemedik" hatasıyla bloklanmasın.
      return const [];
    }
  }

  Future<void> _load() async {
    if (_a == null || _b == null) return;
    if (_isSameAnalysis(_a!, _b!)) {
      if (mounted) await _showSameAnalysisAlert(context);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = {
        'player_a': _toCompareSide(_a!),
        'player_b': _toCompareSide(_b!),
      };
      if (!mounted) return;
      setState(() => _data = data);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Map<String, dynamic> _toCompareSide(PlayerListItem p) {
    final six = p.fifaSix;
    return {
      'id': p.id,
      'name': p.name,
      'position': p.position,
      'ovr': p.fifaCardOvr,
      'skills': {
        'pac': six.pace,
        'sho': six.finishing,
        'pas': six.passing,
        'dri': six.dribbling,
        'def': six.defending,
        'phy': six.strength,
      },
    };
  }

  bool _hasComparableSkills(Map<String, int?> skills) =>
      skills.values.any((v) => v != null && v > 0);

  Future<void> _pickFor({required bool sideA}) async {
    if (_candidatePool.isEmpty && _candidatesFuture != null) {
      await _candidatesFuture;
      if (!mounted) return;
    }
    final anchor = sideA ? _b : _a;
    bool modalOnlyMine = sideA ? _onlyMineA : _onlyMineB;
    final positions = [
      'Tümü',
      ...{
        for (final p in _candidatePool)
          if (p.position.trim().isNotEmpty) p.position.trim(),
      },
    ];
    final picked = await showModalBottomSheet<PlayerListItem>(
      context: context,
      backgroundColor: const Color(0xFF10161F),
      builder: (ctx) {
        String query = '';
        String selectedPosition = 'Tümü';
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final filtered = _candidatePool.where((p) {
              if (!_isScout &&
                  modalOnlyMine &&
                  !_mineKeys.contains(_playerKey(p))) {
                return false;
              }
              final byPosition = selectedPosition == 'Tümü' ||
                  p.position.trim() == selectedPosition;
              if (!byPosition) return false;
              if (query.trim().isEmpty) return true;
              final q = query.toLowerCase();
              return p.name.toLowerCase().contains(q) ||
                  p.position.toLowerCase().contains(q);
            }).toList()
              ..sort((a, b) {
                final byDate = _sortDate(b).compareTo(_sortDate(a));
                if (byDate != 0) return byDate;
                return b.id.compareTo(a.id);
              });

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      onChanged: (v) => setModalState(() => query = v),
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Oyuncu ara...',
                        hintStyle: const TextStyle(color: Colors.white54),
                        prefixIcon: const Icon(
                          Icons.search,
                          color: Colors.white54,
                        ),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.06),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: selectedPosition,
                      dropdownColor: const Color(0xFF10161F),
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Mevki',
                        labelStyle: const TextStyle(color: Colors.white70),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.06),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      items: positions
                          .map(
                            (pos) => DropdownMenuItem<String>(
                              value: pos,
                              child: Text(pos),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setModalState(
                        () => selectedPosition = v ?? 'Tümü',
                      ),
                    ),
                    if (!_isScout) ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilterChip(
                          selected: modalOnlyMine,
                          label: const Text('Sadece benim analizlerim'),
                          onSelected: (v) => setModalState(() {
                            modalOnlyMine = v;
                            if (sideA) {
                              _onlyMineA = v;
                            } else {
                              _onlyMineB = v;
                            }
                          }),
                          backgroundColor: Colors.white.withValues(alpha: 0.06),
                          selectedColor: _green.withValues(alpha: 0.2),
                          checkmarkColor: _green,
                          labelStyle: TextStyle(
                            color: modalOnlyMine ? _green : Colors.white70,
                            fontSize: 12,
                          ),
                          side: BorderSide(
                            color: modalOnlyMine
                                ? _green.withValues(alpha: 0.45)
                                : Colors.white24,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Flexible(
                      child: filtered.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.symmetric(vertical: 24),
                              child: Text(
                                _candidatePool.isEmpty
                                    ? 'Karşılaştırılacak oyuncu bulunamadı. '
                                        'Bağlantını kontrol edip ekranı yeniden aç.'
                                    : 'Sonuç bulunamadı',
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white54),
                              ),
                            )
                          : ListView.builder(
                              shrinkWrap: true,
                              itemCount: filtered.length,
                              itemBuilder: (_, i) {
                                final p = filtered[i];
                                return ListTile(
                                  title: Text(
                                    p.name,
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                  subtitle: Text(
                                    _metaLine(p),
                                    style: const TextStyle(color: Colors.white54),
                                  ),
                                  trailing: !_isScout &&
                                          _mineKeys.contains(_playerKey(p))
                                      ? Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _green.withValues(alpha: 0.18),
                                            borderRadius: BorderRadius.circular(999),
                                          ),
                                          child: const Text(
                                            'Benim',
                                            style: TextStyle(
                                              color: _green,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        )
                                      : const Text(
                                          'Genel',
                                          style: TextStyle(
                                            color: Colors.white38,
                                            fontSize: 11,
                                          ),
                                        ),
                                  onTap: () async {
                                    if (anchor != null &&
                                        _isSameAnalysis(p, anchor)) {
                                      await _showSameAnalysisAlert(ctx);
                                      return;
                                    }
                                    Navigator.pop(ctx, p);
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (picked == null) return;
    setState(() {
      if (sideA) {
        _a = picked;
      } else {
        _b = picked;
      }
    });
    _load();
  }

  Map<String, int?> _skills(Map<String, dynamic>? side) {
    if (side == null) return {};
    final skills = side['skills'];
    if (skills is! Map) return {};
    int? v(String k) {
      final raw = skills[k];
      if (raw == null) return null;
      if (raw is int) return raw > 0 ? raw : null;
      if (raw is num) {
        final n = raw.toInt();
        return n > 0 ? n : null;
      }
      return null;
    }

    return {
      'PAC': v('pac'),
      'SHO': v('sho'),
      'PAS': v('pas'),
      'DRI': v('dri'),
      'DEF': v('def'),
      'PHY': v('phy'),
    };
  }

  static const _keys = ['PAC', 'SHO', 'PAS', 'DRI', 'DEF', 'PHY'];
  static const _labels = ['Hız', 'Şut', 'Pas', 'Dripling', 'Savunma', 'Fizik'];
  static const _short = ['HIZ', 'ŞUT', 'PAS', 'DRİ', 'SAV', 'FİZ'];
  static const _colorA = ScoutiqColors.primary;
  static const _colorB = ScoutiqColors.warning;

  @override
  Widget build(BuildContext context) {
    final sideA = _data?['player_a'] as Map<String, dynamic>?;
    final sideB = _data?['player_b'] as Map<String, dynamic>?;
    final skillsA = _skills(sideA);
    final skillsB = _skills(sideB);
    final ready = !_loading && _a != null && _b != null;
    final comparable =
        ready && _hasComparableSkills(skillsA) && _hasComparableSkills(skillsB);

    return Scaffold(
      appBar: AppBar(titleSpacing: 0, title: const Text('Karşılaştır')),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _sideCard(
                    player: _a,
                    color: _colorA,
                    onTap: () => _pickFor(sideA: true),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Center(
                    child: Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: ScoutiqColors.surfaceLight,
                        border: Border.all(color: ScoutiqColors.border),
                      ),
                      child: Text('VS', style: ScoutiqText.numeric(size: 14, color: ScoutiqColors.textSecondary)),
                    ),
                  ),
                ),
                Expanded(
                  child: _sideCard(
                    player: _b,
                    color: _colorB,
                    onTap: () => _pickFor(sideA: false),
                  ),
                ),
              ],
            ),
          ),
          if (_loadingCandidates)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          const SizedBox(height: 20),
          if (_loading)
            const Padding(
              padding: EdgeInsets.only(top: 40),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (_error != null)
            Text(_error!, style: ScoutiqText.body(size: 13.5, color: ScoutiqColors.error)),
          if ((_a == null || _b == null) && !_loading)
            ScoutiqEmptyState(
              icon: Icons.compare_arrows_rounded,
              title: _a == null && _b == null
                  ? 'İki analiz seç'
                  : '${_a == null ? 'Sol' : 'Sağ'} tarafı seç',
              message: 'Kartlara dokunarak oyuncu ya da kendi analizlerinden birini seç.',
            ),
          if (comparable) ...[
            ScoutiqCard(
              padding: const EdgeInsets.fromLTRB(12, 18, 12, 16),
              child: Column(
                children: [
                  Center(
                    child: StatRadar(
                      size: 240,
                      color: _colorA,
                      compareColor: _colorB,
                      stats: [
                        for (var i = 0; i < _keys.length; i++)
                          (label: _short[i], value: skillsA[_keys[i]]),
                      ],
                      compare: [for (final k in _keys) skillsB[k]],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _legend(_a!.name, _colorA),
                      const SizedBox(width: 18),
                      _legend(_b!.name, _colorB),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _metricTable(skillsA, skillsB),
          ] else if (ready) ...[
            _ovrOnlyCompareCard(sideA, sideB),
          ],
        ],
      ),
    );
  }

  Widget _legend(String name, Color color) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 120),
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ScoutiqText.label(size: 12.5, color: ScoutiqColors.textSecondary),
            ),
          ),
        ],
      );

  Widget _sideCard({
    required PlayerListItem? player,
    required Color color,
    required VoidCallback onTap,
  }) {
    final p = player;
    return ScoutiqCard(
      onTap: onTap,
      radius: 20,
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      borderColor: p == null ? ScoutiqColors.border : color.withValues(alpha: 0.45),
      child: p == null
          ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: 0.12),
                  ),
                  child: Icon(Icons.add_rounded, color: color),
                ),
                const SizedBox(height: 10),
                Text('Oyuncu seç', style: ScoutiqText.title(size: 14, color: color)),
              ],
            )
          : Column(
              children: [
                ScoutiqAvatar(name: p.name, imageUrl: p.profileImageUrl, size: 46),
                const SizedBox(height: 8),
                Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: ScoutiqText.title(size: 14),
                ),
                const SizedBox(height: 2),
                Text(
                  '${p.position} · ${_fmtDate(p)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: ScoutiqText.body(size: 11.5),
                ),
                const SizedBox(height: 8),
                Text(
                  '${p.fifaCardOvr}',
                  style: ScoutiqText.numeric(size: 30, color: color),
                ),
              ],
            ),
    );
  }

  Widget _ovrOnlyCompareCard(
    Map<String, dynamic>? sideA,
    Map<String, dynamic>? sideB,
  ) {
    final ovrA = sideA?['overall_rating'] ?? sideA?['ovr'] ?? _a?.fifaCardOvr;
    final ovrB = sideB?['overall_rating'] ?? sideB?['ovr'] ?? _b?.fifaCardOvr;
    return ScoutiqCard(
      child: Column(
        children: [
          Text('Genel puan', style: ScoutiqText.body(size: 13)),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Text('$ovrA', style: ScoutiqText.numeric(size: 40, color: _colorA)),
              Text('vs', style: ScoutiqText.body(size: 14)),
              Text('$ovrB', style: ScoutiqText.numeric(size: 40, color: _colorB)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Bu analizlerde özellik puanları yok; yalnızca genel puan karşılaştırıldı.',
            textAlign: TextAlign.center,
            style: ScoutiqText.body(size: 12.5, color: ScoutiqColors.textMuted),
          ),
        ],
      ),
    );
  }

  /// Her özellik için iki oyuncunun çubuğu; üstün olan taraf vurgulanır.
  Widget _metricTable(Map<String, int?> a, Map<String, int?> b) {
    return ScoutiqCard(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        children: [
          for (var i = 0; i < _keys.length; i++)
            _metricRow(_labels[i], a[_keys[i]], b[_keys[i]], last: i == _keys.length - 1),
        ],
      ),
    );
  }

  Widget _metricRow(String label, int? va, int? vb, {required bool last}) {
    final aWins = (va ?? 0) > (vb ?? 0);
    final bWins = (vb ?? 0) > (va ?? 0);
    Widget bar(int? v, Color c, {required bool alignRight, required bool winner}) {
      final f = ((v ?? 0) / 99).clamp(0.0, 1.0);
      return ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: SizedBox(
          height: 6,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: ScoutiqColors.surfaceLight),
              FractionallySizedBox(
                alignment: alignRight ? Alignment.centerRight : Alignment.centerLeft,
                widthFactor: f,
                child: ColoredBox(color: winner ? c : c.withValues(alpha: 0.45)),
              ),
            ],
          ),
        ),
      );
    }

    Text value(int? v, Color c, bool winner) => Text(
          v == null ? '—' : '$v',
          style: ScoutiqText.numeric(
            size: 20,
            color: v == null
                ? ScoutiqColors.textMuted
                : (winner ? c : ScoutiqColors.textPrimary),
          ),
        );

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: last ? null : const Border(bottom: BorderSide(color: ScoutiqColors.border)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(width: 40, child: value(va, _colorA, aWins)),
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: ScoutiqText.label(size: 12.5, color: ScoutiqColors.textSecondary),
                ),
              ),
              SizedBox(
                width: 40,
                child: Align(alignment: Alignment.centerRight, child: value(vb, _colorB, bWins)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(child: bar(va, _colorA, alignRight: true, winner: aWins)),
              const SizedBox(width: 6),
              Expanded(child: bar(vb, _colorB, alignRight: false, winner: bWins)),
            ],
          ),
        ],
      ),
    );
  }
}
