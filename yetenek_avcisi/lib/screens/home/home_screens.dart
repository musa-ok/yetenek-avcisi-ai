part of 'package:yetenek_avcisi/main.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    currentUserNotifier.addListener(_onUserChanged);
    _refreshPlayerSessionCount();
  }

  @override
  void dispose() {
    currentUserNotifier.removeListener(_onUserChanged);
    super.dispose();
  }

  void _onUserChanged() {
    _refreshPlayerSessionCount();
  }

  Future<void> _refreshPlayerSessionCount() async {
    final user = currentUserNotifier.value;
    if (user?.role != 'Futbolcu') {
      myAnalysisSessionCountNotifier.value = 0;
      return;
    }
    try {
      final mine = await MultiUploadService.listMyAnalyses();
      myAnalysisSessionCountNotifier.value = mine.length;
      homeMergedStatsNotifier.value = buildMergedLatestSixStats(mine);
    } catch (_) {
      myAnalysisSessionCountNotifier.value = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10nScope.of(context);

    return ListenableBuilder(
      listenable: currentUserNotifier,
      builder: (context, _) {
        final user = currentUserNotifier.value;
        if (user == null) return const SessionRouter();

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: ScoutiqTheme.overlayStyle,
          child: Scaffold(
            extendBody: true,
            body: ScoutiqBackdrop(
              intensity: 0.75,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: KeyedSubtree(
                  key: ValueKey(_currentIndex),
                  child: [
                    ScoutDashboardScreen(
                      user: user,
                      onOpenExplore: () => setState(() => _currentIndex = 1),
                    ),
                    const ExploreScreen(),
                    const ClubProfileScreen(),
                  ][_currentIndex],
                ),
              ),
            ),
            bottomNavigationBar: ScoutiqBottomNav(
              currentIndex: _currentIndex,
              onTap: (index) => setState(() => _currentIndex = index),
              items: [
                ScoutiqNavItem(
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                  label: l.tabHome,
                ),
                ScoutiqNavItem(
                  icon: Icons.explore_outlined,
                  activeIcon: Icons.explore_rounded,
                  label: l.tabDiscover,
                ),
                ScoutiqNavItem(
                  icon: Icons.person_outline_rounded,
                  activeIcon: Icons.person_rounded,
                  label: l.tabProfile,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class ScoutDashboardScreen extends StatefulWidget {
  const ScoutDashboardScreen({
    super.key,
    required this.user,
    this.onOpenExplore,
  });

  final AuthenticatedUser user;
  final VoidCallback? onOpenExplore;

  @override
  State<ScoutDashboardScreen> createState() => _ScoutDashboardScreenState();
}

class _HomePlayerQuickActionsRow extends StatelessWidget {
  const _HomePlayerQuickActionsRow({
    required this.horizontal,
    required this.uploadLabel,
    required this.compareLabel,
    required this.exploreLabel,
    required this.onUpload,
    required this.onCompare,
    required this.onExplore,
  });

  final double horizontal;
  final String uploadLabel;
  final String compareLabel;
  final String exploreLabel;
  final VoidCallback onUpload;
  final VoidCallback onCompare;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final l = L10nScope.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(horizontal, 0, horizontal, 20),
      child: Column(
        children: [
          _HomeUploadBanner(
            title: uploadLabel,
            subtitle: l.en
                ? 'Upload your match highlights and let AI rate six skills.'
                : 'Maç özetini yükle, yapay zekâ altı özellikte puanlasın.',
            onTap: onUpload,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ScoutiqActionTile(
                  icon: Icons.emoji_events_outlined,
                  title: 'Sıralama',
                  subtitle: 'Yaş grubunda kaçıncısın?',
                  color: ScoutiqColors.gold,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const LeaderboardScreen()),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ScoutiqActionTile(
                  icon: Icons.compare_arrows_rounded,
                  title: compareLabel,
                  subtitle: 'Kendinle yarış',
                  color: ScoutiqColors.secondary,
                  onTap: onCompare,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Futbolcu ana sayfasının birincil çağrısı: yeni analiz yükle.
class _HomeUploadBanner extends StatelessWidget {
  const _HomeUploadBanner({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(ScoutiqRadii.card);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Ink(
          padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                ScoutiqColors.primary.withValues(alpha: 0.20),
                ScoutiqColors.primary.withValues(alpha: 0.05),
              ],
            ),
            border: Border.all(
              color: ScoutiqColors.primary.withValues(alpha: 0.30),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: ScoutiqText.title(
                        size: 17,
                        weight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: ScoutiqText.body(size: 13, height: 1.35),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: ScoutiqGradients.primary,
                  boxShadow: ScoutiqShadows.glow(),
                ),
                child: const Icon(
                  Icons.add_rounded,
                  color: ScoutiqColors.onPrimary,
                  size: 26,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeQuickActionsRow extends StatelessWidget {
  const _HomeQuickActionsRow({
    required this.horizontal,
    required this.compareLabel,
    required this.exploreLabel,
    required this.onCompare,
    required this.onExplore,
  });

  final double horizontal;
  final String compareLabel;
  final String exploreLabel;
  final VoidCallback onCompare;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    Widget pair(Widget a, Widget b) => IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: a),
              const SizedBox(width: 10),
              Expanded(child: b),
            ],
          ),
        );
    return Padding(
      padding: EdgeInsets.fromLTRB(horizontal, 0, horizontal, 24),
      child: Column(
        children: [
          pair(
            _HomeQuickActionTile(
              icon: Icons.explore_outlined,
              label: exploreLabel,
              hint: 'Yetenek havuzunu filtrele',
              onPressed: onExplore,
            ),
            _HomeQuickActionTile(
              icon: Icons.compare_arrows_rounded,
              label: compareLabel,
              hint: 'İki oyuncu yan yana',
              color: ScoutiqColors.secondary,
              onPressed: onCompare,
            ),
          ),
          const SizedBox(height: 10),
          pair(
            _HomeQuickActionTile(
              icon: Icons.emoji_events_outlined,
              label: 'Sıralama',
              hint: 'Yaş grubunun en iyileri',
              color: ScoutiqColors.gold,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const LeaderboardScreen()),
              ),
            ),
            _HomeQuickActionTile(
              icon: Icons.notifications_active_outlined,
              label: 'Kayıtlı aramalar',
              hint: 'Uyan oyuncu çıkınca haber al',
              color: ScoutiqColors.sky,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SavedSearchesScreen()),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Arka planda süren analiz — kullanıcı beklemeden uygulamayı kullanabilir.
class _AnalysisInProgressCard extends StatelessWidget {
  const _AnalysisInProgressCard({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return ScoutiqCard(
      radius: 22,
      gradient: ScoutiqGradients.hero,
      borderColor: ScoutiqColors.primary.withValues(alpha: 0.28),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const _PulsingDot(),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      count > 1 ? '$count analizin sürüyor' : 'Analizin sürüyor',
                      style: ScoutiqText.title(size: 16, weight: FontWeight.w800),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Genelde 1–3 dakika sürer. Bitince bildirim gelecek; bu arada uygulamayı kullanabilirsin.',
                      style: ScoutiqText.body(size: 12.5, height: 1.35),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: const LinearProgressIndicator(minHeight: 4),
          ),
        ],
      ),
    );
  }
}

class _PulsingDot extends StatefulWidget {
  const _PulsingDot();

  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 40,
      height: 40,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 16 + 24 * _c.value,
              height: 16 + 24 * _c.value,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ScoutiqColors.primary.withValues(alpha: 0.35 * (1 - _c.value)),
              ),
            ),
            const Icon(Icons.auto_awesome_rounded, size: 20, color: ScoutiqColors.primary),
          ],
        ),
      ),
    );
  }
}

/// "Bu hafta N scout profiline baktı" + son 7 günün çubukları.
class _ProfileViewsCard extends StatelessWidget {
  const _ProfileViewsCard({required this.summary});

  final ProfileViewsSummary summary;

  @override
  Widget build(BuildContext context) {
    final n = summary.uniqueScouts;
    final daily = summary.daily.isEmpty ? List.filled(7, 0) : summary.daily;
    final peak = daily.fold<int>(1, (a, b) => b > a ? b : a);
    const days = ['Pt', 'Sa', 'Ça', 'Pe', 'Cu', 'Ct', 'Pz'];
    final today = DateTime.now().weekday; // 1 = Pazartesi
    return ScoutiqCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.visibility_outlined, size: 16, color: ScoutiqColors.sky),
                    const SizedBox(width: 6),
                    Text('Profil görüntülenme', style: ScoutiqText.body(size: 12.5)),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '$n',
                      style: ScoutiqText.numeric(size: 40, color: ScoutiqColors.textPrimary),
                    ),
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        n == 0 ? 'scout bu hafta' : 'scout bu hafta baktı',
                        style: ScoutiqText.label(size: 13, color: ScoutiqColors.textSecondary),
                      ),
                    ),
                  ],
                ),
                if (n == 0)
                  Text(
                    'Yeni bir analiz Keşfet\'te öne çıkmanı sağlar.',
                    style: ScoutiqText.body(size: 12, color: ScoutiqColors.textMuted),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            height: 64,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < daily.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(left: 5),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 500),
                          curve: Curves.easeOutCubic,
                          width: 10,
                          height: 4 + 36 * (daily[i] / peak),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(4),
                            color: daily[i] > 0
                                ? ScoutiqColors.sky
                                : ScoutiqColors.surfaceHigh,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          days[(today - (daily.length - 1 - i) - 1) % 7],
                          style: ScoutiqText.body(size: 9.5, color: ScoutiqColors.textMuted),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeQuickActionTile extends StatelessWidget {
  const _HomeQuickActionTile({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.hint,
    this.color = ScoutiqColors.primary,
  });

  final IconData icon;
  final String label;
  final String? hint;
  final VoidCallback onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ScoutiqCard(
      onTap: onPressed,
      radius: 20,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const Spacer(),
              const Icon(
                Icons.arrow_outward_rounded,
                color: ScoutiqColors.textMuted,
                size: 18,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ScoutiqText.title(size: 16, weight: FontWeight.w800),
          ),
          if (hint != null) ...[
            const SizedBox(height: 4),
            Text(
              hint!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: ScoutiqText.body(size: 12.5, height: 1.3),
            ),
          ],
        ],
      ),
    );
  }
}

PlayerListItem _playerListItemFromMultiVideo(MultiVideoPlayer p) {
  return PlayerListItem.fromJson({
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
    'analysis_version': p.analysisVersion ?? p.analysisType,
    'recommended_position': p.recommendedPosition,
    'pace': p.pace,
    'finishing': p.finishing,
    'passing': p.passing,
    'dribbling': p.dribbling,
    'defending': p.defending,
    'strength': p.strength,
    'physical_attributes': p.physicalAttributes,
    'updated_at': p.updatedAt,
  });
}

class _ScoutDashboardScreenState extends State<ScoutDashboardScreen> {
  Future<List<PlayerListItem>>? _playersFuture;
  PlayerListItem? _compareAnchorPlayer;
  List<PlayerListItem> _myAnalysesForCompare = const [];
  bool _myAnalysesLoading = true;
  List<int> _recentOvrTrend = const [];
  MultiVideoPlayer? _latestCompletedAnalysis;

  /// Arka planda süren analizler (pending / processing).
  List<MultiVideoPlayer> _activeAnalyses = const [];
  Timer? _analysisPoll;
  ProfileViewsSummary? _profileViews;

  bool get _isPlayer => widget.user.role.toLowerCase() == 'futbolcu';

  @override
  void initState() {
    super.initState();
    _playersFuture = BackendApi.fetchPlayers();
    _loadLatestAnalysis();
    _loadProfileViews();
    playersRefreshNotifier.addListener(_onPlayersRefreshSignal);
  }

  @override
  void dispose() {
    _analysisPoll?.cancel();
    playersRefreshNotifier.removeListener(_onPlayersRefreshSignal);
    super.dispose();
  }

  Future<void> _loadProfileViews() async {
    if (!_isPlayer) return;
    try {
      final summary = await EngagementApi.profileViews();
      if (mounted) setState(() => _profileViews = summary);
    } catch (_) {
      // Sayaç olmadan da ana sayfa çalışır.
    }
  }

  void _syncAnalysisPolling() {
    if (_activeAnalyses.isEmpty) {
      _analysisPoll?.cancel();
      _analysisPoll = null;
      return;
    }
    _analysisPoll ??= Timer.periodic(
      const Duration(seconds: 8),
      (_) => _checkActiveAnalyses(),
    );
  }

  Future<void> _checkActiveAnalyses() async {
    final finished = <MultiVideoPlayer>[];
    for (final session in _activeAnalyses) {
      try {
        final status = await MultiUploadService.fetchAnalysisStatus(session.id);
        if (status == 'completed' || status == 'failed') finished.add(session);
      } catch (_) {}
    }
    if (finished.isEmpty || !mounted) return;
    await _loadLatestAnalysis();
    if (!mounted) return;
    final done = finished.first;
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      SnackBar(
        content: const Text('Analizin tamamlandı.'),
        action: SnackBarAction(
          label: 'Sonucu gör',
          onPressed: () async {
            try {
              final fresh = await MultiUploadService.getPlayerDetail(done.id);
              if (!mounted) return;
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => PlayerStatsScreen(player: fresh)),
              );
              _reloadPlayers();
            } catch (_) {}
          },
        ),
      ),
    );
  }

  void _onPlayersRefreshSignal() {
    if (!mounted) return;
    _reloadPlayers();
  }

  void _reloadPlayers() {
    setState(() {
      _playersFuture = BackendApi.fetchPlayers();
    });
    _loadLatestAnalysis();
    _loadProfileViews();
  }

  static bool _hasPublicScoutReport(PlayerListItem p) {
    final r = p.aiScoutReport;
    return r != null &&
        r.trim().isNotEmpty &&
        r != 'Rapor oluşturulamadı';
  }

  /// Futbolcu ana sayfa — yalnızca kendi tamamlanmış analiz oturumları.
  List<PlayerListItem> _playerFeaturedCarousel(
    List<PlayerListItem> players,
    int userId,
  ) {
    return players
        .where((p) => p.userId == userId && _hasPublicScoutReport(p))
        .toList()
      ..sort((a, b) => b.overallRating.compareTo(a.overallRating));
  }

  /// Scout ana sayfa öne çıkanlar.
  List<PlayerListItem> _scoutFeaturedCarousel(
    List<PlayerListItem> players,
    int userId,
  ) {
    return players
        .where((p) => p.userId != userId && _hasPublicScoutReport(p))
        .toList()
      ..sort((a, b) => b.overallRating.compareTo(a.overallRating));
  }

  Future<void> _openVideoUpload(BuildContext context) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MultiUploadScreen(key: UniqueKey(), forceNew: true),
      ),
    );
    _reloadPlayers();
    profileCompletionVersion.value++;
  }

  HomeMergedStatsLabels _playerStatsLabels(L10n l) {
    return HomeMergedStatsLabels(
      sectionTitle: l.sectionMyStats,
      ratingOverall: l.ratingOverall,
      statPace: l.statPace,
      statShooting: l.statShooting,
      statPassing: l.statPassing,
      statDribbling: l.statDribbling,
      statDefending: l.statDefending,
      statPhysical: l.statPhysical,
      myStatsEmptyHint: l.myStatsEmptyHint,
      shareStats: l.shareStats,
      shareFailed: l.shareFailed,
      appName: AppConstants.appName,
      ovrRise7d: l.homeOvrRise7d,
    );
  }

  /// Tüm analizlerden özellik bazlı en güncel ölçümler → ana sayfa notifier.
  Future<void> _loadLatestAnalysis() async {
    if (mounted) setState(() => _myAnalysesLoading = true);
    try {
      final mine = await MultiUploadService.listMyAnalyses();
      myAnalysisSessionCountNotifier.value = mine.length;
      homeMergedStatsNotifier.value = buildMergedLatestSixStats(mine);

      final completed = mine.where((p) => p.isComplete).toList()
        ..sort((a, b) {
          final da = a.updatedAt ?? a.createdAt ?? '';
          final db = b.updatedAt ?? b.createdAt ?? '';
          return db.compareTo(da);
        });
      final active = mine.where((p) => p.analysisProcessing).toList();
      final ovrSeries = buildStatHistorySeries(mine)['ovr'] ?? [];
      final ovrValues = ovrSeries.map((p) => p.value).toList();
      final mapped =
          completed.map(_playerListItemFromMultiVideo).toList(growable: false);
      if (!mounted) return;
      setState(() {
        _myAnalysesForCompare = mapped;
        _compareAnchorPlayer = mapped.isNotEmpty ? mapped.first : null;
        _recentOvrTrend = ovrValues.length > 3
            ? ovrValues.sublist(ovrValues.length - 3)
            : ovrValues;
        _latestCompletedAnalysis =
            completed.isNotEmpty ? completed.first : null;
        _activeAnalyses = active;
      });
      _syncAnalysisPolling();
    } catch (_) {
      homeMergedStatsNotifier.value = null;
      if (!mounted) return;
      setState(() {
        _myAnalysesForCompare = const [];
        _compareAnchorPlayer = null;
        _recentOvrTrend = const [];
        _latestCompletedAnalysis = null;
      });
    } finally {
      if (mounted) setState(() => _myAnalysesLoading = false);
    }
  }

  void _openPlayerCompareHub(
    BuildContext context,
    List<PlayerListItem> discoverPool,
  ) {
    final pool = <String, PlayerListItem>{};
    for (final p in discoverPool.where(_hasPublicScoutReport)) {
      pool['${p.source}:${p.id}'] = p;
    }
    for (final p in _myAnalysesForCompare) {
      pool['${p.source}:${p.id}'] = p;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlayerCompareScreen(
          allPlayers: pool.values.toList(),
        ),
      ),
    );
  }

  void _openScoutCompareHub(
    BuildContext context,
    List<PlayerListItem> discoverPool,
  ) {
    final pool = discoverPool.where(_hasPublicScoutReport).toList()
      ..sort((a, b) => b.overallRating.compareTo(a.overallRating));
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlayerCompareScreen(
          allPlayers: pool,
        ),
      ),
    );
  }

  Widget _buildFeaturedCarouselSection({
    required double horizontal,
    required bool playersLoading,
    required bool loadFailed,
    required List<PlayerListItem> carousel,
    required VoidCallback onRetry,
    required String loadHint,
    required String retryLabel,
    required String emptyHint,
  }) {
    if (playersLoading) {
      return ScoutHomeCarouselSkeleton(horizontal: horizontal);
    }
    if (loadFailed) {
      return Padding(
        padding: EdgeInsets.fromLTRB(horizontal, 12, horizontal, 12),
        child: ScoutiqCard(
          padding: EdgeInsets.zero,
          child: ScoutiqEmptyState(
            compact: true,
            icon: Icons.wifi_off_rounded,
            title: loadHint,
            actionLabel: retryLabel,
            onAction: onRetry,
          ),
        ),
      );
    }
    if (carousel.isEmpty) {
      return Padding(
        padding: EdgeInsets.fromLTRB(horizontal, 12, horizontal, 12),
        child: ScoutiqCard(
          padding: EdgeInsets.zero,
          child: SizedBox(
            width: double.infinity,
            child: ScoutiqEmptyState(
              compact: true,
              icon: Icons.person_search_rounded,
              title: emptyHint,
            ),
          ),
        ),
      );
    }
    return SizedBox(
      height: 214,
      child: ListView.separated(
        padding: EdgeInsets.fromLTRB(horizontal, 14, horizontal, 12),
        physics: const BouncingScrollPhysics(),
        scrollDirection: Axis.horizontal,
        itemCount: carousel.length,
        itemBuilder: (context, index) =>
            CarouselPlayerCard(player: carousel[index]),
        separatorBuilder: (context, index) => const SizedBox(width: 12),
      ),
    );
  }

  String _greeting(L10n l) {
    final hour = DateTime.now().hour;
    if (hour < 5) return l.en ? 'Good night' : 'İyi geceler';
    if (hour < 12) return l.en ? 'Good morning' : 'Günaydın';
    if (hour < 18) return l.en ? 'Good afternoon' : 'İyi günler';
    return l.en ? 'Good evening' : 'İyi akşamlar';
  }

  Widget _buildHeader(BuildContext context, L10n l) {
    final user = widget.user;
    return Row(
      children: [
        ScoutiqAvatar(
          name: user.displayName,
          imageUrl: user.profileImageUrl,
          size: 46,
          ring: true,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_greeting(l), style: ScoutiqText.body(size: 13)),
              const SizedBox(height: 2),
              Text(
                user.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ScoutiqText.title(size: 20, weight: FontWeight.w800),
              ),
            ],
          ),
        ),
        if (user.role.toLowerCase() == 'scout') ...[
          const SizedBox(width: 10),
          ScoutiqIconButton(
            icon: Icons.favorite_border_rounded,
            tooltip: l.favorites,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ShortlistScreen(
                  onOpenPlayer: (player) => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => PlayerDetailScreen(player: player),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
        const SizedBox(width: 10),
        ScoutiqIconButton(
          icon: Icons.notifications_none_rounded,
          tooltip: l.notifications,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const NotificationsScreen()),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    const horizontal = ScoutiqSpace.page;
    final l = L10nScope.of(context);
    final role = widget.user.role;
    final bottomInset = MediaQuery.paddingOf(context).bottom + 24;

    return FutureBuilder<List<PlayerListItem>>(
      future: _playersFuture,
      builder: (context, playerSnap) {
        final players =
            playerSnap.connectionState == ConnectionState.done &&
                playerSnap.hasData
            ? playerSnap.data!
            : <PlayerListItem>[];
        final playersLoading =
            playerSnap.connectionState == ConnectionState.waiting;
        final loadFailed = playerSnap.hasError;
        return ValueListenableBuilder<MergedLatestSixStats?>(
          valueListenable: homeMergedStatsNotifier,
          builder: (context, merged, _) {
            final isPlayer = role.toLowerCase() == 'futbolcu';
            final isScout = !isPlayer;
            final carousel = (isPlayer
                    ? _playerFeaturedCarousel(players, widget.user.id)
                    : _scoutFeaturedCarousel(players, widget.user.id))
                .take(12)
                .toList();
            final carouselTitle =
                isPlayer ? l.homeMyAnalyses : l.dashboardPoolPreview;
            final carouselEmptyHint =
                isPlayer ? l.homeMyAnalysesEmpty : l.rosterEmptyHint;
            final mergedForUi = merged ??
                (isPlayer
                    ? const MergedLatestSixStats(sessionCount: 0, overallRating: 0)
                    : null);
            final scoutPool = players.where(_hasPublicScoutReport).toList()
              ..sort((a, b) => b.overallRating.compareTo(a.overallRating));
            const scoutHomePreviewLimit = 5;
            final scoutPreviewPlayers =
                scoutPool.take(scoutHomePreviewLimit).toList();
            final scoutHasMorePlayers =
                scoutPool.length > scoutHomePreviewLimit;
            final playerHasStats =
                mergedForUi != null && mergedForUi.hasMeasurableStats;

            final playerActions = SliverToBoxAdapter(
              child: _HomePlayerQuickActionsRow(
                horizontal: horizontal,
                uploadLabel: l.homeQuickUpload,
                compareLabel: l.homeQuickCompare,
                exploreLabel: l.homeQuickExplore,
                onUpload: () => _openVideoUpload(context),
                onCompare: () => _openPlayerCompareHub(context, players),
                onExplore: widget.onOpenExplore ?? () {},
              ),
            );
            final playerStats = SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  horizontal,
                  0,
                  horizontal,
                  20,
                ),
                child: _myAnalysesLoading || mergedForUi == null
                    ? const PlayerHomeMergedStatsSkeleton()
                    : HomeMergedStatsSection(
                        merged: mergedForUi,
                        labels: _playerStatsLabels(l),
                        playerName: widget.user.displayName,
                        recentOvrTrend: _recentOvrTrend,
                        onOpenDevelopment: _latestCompletedAnalysis == null
                            ? null
                            : () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => PlayerStatsScreen(
                                      player: _latestCompletedAnalysis!,
                                    ),
                                  ),
                                ),
                      ),
              ),
            );

            return SafeArea(
              bottom: false,
              child: RefreshIndicator(
                color: ScoutiqColors.primary,
                backgroundColor: ScoutiqColors.surfaceLight,
                onRefresh: () async {
                  _reloadPlayers();
                  try {
                    await _playersFuture;
                  } catch (_) {}
                },
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          horizontal,
                          10,
                          horizontal,
                          22,
                        ),
                        child: _buildHeader(context, l),
                      ),
                    ),
                    if (isScout)
                      SliverToBoxAdapter(
                        child: _HomeQuickActionsRow(
                          horizontal: horizontal,
                          compareLabel: l.homeQuickCompare,
                          exploreLabel: l.homeQuickExplore,
                          onCompare: () =>
                              _openScoutCompareHub(context, players),
                          onExplore: widget.onOpenExplore ?? () {},
                        ),
                      ),
                    if (isPlayer && _activeAnalyses.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            horizontal,
                            0,
                            horizontal,
                            16,
                          ),
                          child: _AnalysisInProgressCard(
                            count: _activeAnalyses.length,
                          ),
                        ),
                      ),
                    if (isPlayer)
                      SliverToBoxAdapter(
                        child: ProfileCompletionSection(
                          compact: true,
                          padding: const EdgeInsets.fromLTRB(
                            horizontal,
                            0,
                            horizontal,
                            20,
                          ),
                          onEditProfile: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const EditProfileScreen(),
                              ),
                            );
                            _reloadPlayers();
                          },
                          onUploadVideo: () => _openVideoUpload(context),
                        ),
                      ),
                    // Analizi olan futbolcu önce kartını, olmayan önce yükleme çağrısını görür.
                    if (isPlayer && (playerHasStats || _myAnalysesLoading)) ...[
                      playerStats,
                      playerActions,
                    ],
                    if (isPlayer && !(playerHasStats || _myAnalysesLoading)) ...[
                      playerActions,
                      playerStats,
                    ],
                    if (isPlayer && _profileViews != null)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            horizontal,
                            0,
                            horizontal,
                            24,
                          ),
                          child: _ProfileViewsCard(summary: _profileViews!),
                        ),
                      ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: horizontal,
                        ),
                        child: ScoutiqSectionHeader(
                          title: carouselTitle,
                          count: playersLoading || loadFailed
                              ? null
                              : '${carousel.length}',
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: _buildFeaturedCarouselSection(
                        horizontal: horizontal,
                        playersLoading: playersLoading,
                        loadFailed: loadFailed,
                        carousel: carousel,
                        onRetry: _reloadPlayers,
                        loadHint: l.playersLoadHint,
                        retryLabel: l.tapRetryPlayers,
                        emptyHint: carouselEmptyHint,
                      ),
                    ),
                    if (isScout &&
                        (playersLoading || scoutPreviewPlayers.isNotEmpty))
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            horizontal,
                            12,
                            horizontal,
                            0,
                          ),
                          child: ScoutiqSectionHeader(
                            title: l.registeredPlayersSection,
                            actionLabel: playersLoading || !scoutHasMorePlayers
                                ? null
                                : l.homeSeeAllInExplore,
                            onAction: widget.onOpenExplore,
                          ),
                        ),
                      ),
                    if (isScout && playersLoading)
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            horizontal,
                            12,
                            horizontal,
                            20,
                          ),
                          child: ScoutHomeListSkeleton(),
                        ),
                      ),
                    if (isScout &&
                        !playersLoading &&
                        !loadFailed &&
                        scoutPreviewPlayers.isNotEmpty)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(
                          horizontal,
                          12,
                          horizontal,
                          8,
                        ),
                        sliver: SliverList.separated(
                          itemBuilder: (context, index) => DashboardPlayerRow(
                            player: scoutPreviewPlayers[index],
                            rank: index + 1,
                          ),
                          separatorBuilder: (context, index) =>
                              const SizedBox(height: 10),
                          itemCount: scoutPreviewPlayers.length,
                        ),
                      ),
                    SliverToBoxAdapter(child: SizedBox(height: bottomInset)),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Scout için iletişim akışı (bkz. contact_flow.dart). Dönüş: yeni istek durumu.
Future<String?> launchWhatsAppForPlayer(
  BuildContext context,
  PlayerListItem player,
) =>
    startContactFlow(context, player);
