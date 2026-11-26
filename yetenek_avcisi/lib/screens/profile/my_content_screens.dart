part of 'package:yetenek_avcisi/main.dart';

class MyStatisticsScreen extends StatefulWidget {
  const MyStatisticsScreen({super.key});

  @override
  State<MyStatisticsScreen> createState() => _MyStatisticsScreenState();
}

class _MyStatisticsScreenState extends State<MyStatisticsScreen> with WidgetsBindingObserver {
  List<MultiVideoPlayer> players = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadMyPlayers();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Uygulama foreground'a döndüğünde verileri yenile
    if (state == AppLifecycleState.resumed) {
      _loadMyPlayers();
    }
  }

  Future<void> _loadMyPlayers() async {
    if (mounted) setState(() => isLoading = true);
    try {
      final myPlayers = (await MultiUploadService.listMyAnalyses())
          .where((p) => p.videos.any((v) => v.isUploaded))
          .toList();

      if (mounted) {
        setState(() {
          players = myPlayers;
          isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Veriler yüklenemedi: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n(appLanguageNotifier.value);
    
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'İstatistiklerim',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh, color: AppColors.accentGreen),
            onPressed: () {
              setState(() => isLoading = true);
              _loadMyPlayers();
            },
            tooltip: 'Yenile',
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.accentGreen,
        backgroundColor: AppColors.surface,
        onRefresh: _loadMyPlayers,
        child: isLoading
            ? Center(child: CircularProgressIndicator(color: AppColors.accentGreen))
            : players.isEmpty
                ? ListView(children: [SizedBox(height: 200), _buildEmptyState(l)])
                : _buildStatsList(),
      ),
    );
  }

  Widget _buildEmptyState(L10n l) {
    return ScoutiqEmptyState(
      icon: Icons.insights_rounded,
      title: 'Henüz video yüklemesi yapmadınız',
      message: 'İlk maç özetini yükle, istatistiklerin burada birikir.',
      actionLabel: 'Video Yükle',
      onAction: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => MultiUploadScreen()),
        );
      },
    );
  }

  Widget _buildStatsList() {
    final completedPlayers = players
        .where((p) =>
            p.isComplete &&
            (p.aiSummaryReport?.isNotEmpty ?? false) &&
            p.aiSummaryReport != 'Rapor oluşturulamadı')
        .toList()
      ..sort((a, b) {
        final da = a.updatedAt ?? a.createdAt ?? '';
        final db = b.updatedAt ?? b.createdAt ?? '';
        final byDate = db.compareTo(da);
        if (byDate != 0) return byDate;
        return b.id.compareTo(a.id);
      });
    final incompletePlayers = players.where((p) => !p.isComplete).toList();

    if (completedPlayers.isEmpty && incompletePlayers.isEmpty) {
      return ListView(
        padding: EdgeInsets.all(16),
        children: [_buildEmptyUploadPrompt()],
      );
    }

    return ListView(
      padding: EdgeInsets.all(16),
      children: [
        if (completedPlayers.isNotEmpty) ...[
          Text(
            'Analiz oturumları',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.7),
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 10),
          ...completedPlayers.map(_buildSessionChip),
        ],
        ...incompletePlayers.map(_buildPremiumPlayerCard),
      ],
    );
  }

  Widget _buildSessionChip(MultiVideoPlayer player) {
    final date = formatSessionDateLabel(player);
    final tests = player.slotBreakdown.length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ScoutiqCard(
        radius: 18,
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PlayerStatsScreen(
              player: player,
              onAnalysisComplete: _loadMyPlayers,
            ),
          ),
        ).then((_) => _loadMyPlayers()),
        child: Row(
          children: [
            OvrBadge(ovr: player.overallRating, size: 46),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    player.position,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ScoutiqText.title(size: 15.5),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    [
                      if (date.isNotEmpty) date,
                      '$tests ölçüm',
                    ].join(' · '),
                    style: ScoutiqText.body(size: 12.5),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: ScoutiqColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyUploadPrompt() {
    return Container(
      margin: EdgeInsets.only(top: 60),
      padding: EdgeInsets.all(32),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.accentGreen.withOpacity(0.08),
            Colors.transparent,
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.accentGreen.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          Icon(Icons.sports_soccer, size: 64, color: AppColors.accentGreen.withOpacity(0.7)),
          SizedBox(height: 20),
          Text(
            'Henüz analiz yok',
            style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 8),
          Text(
            'Videolarınızı yükleyip analiz tamamlayın',
            style: TextStyle(color: Colors.white54, fontSize: 14),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => MultiUploadScreen()),
            ).then((_) => _loadMyPlayers()),
            icon: Icon(Icons.add),
            label: Text('Video Yükle'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentGreen,
              foregroundColor: Colors.black,
              padding: EdgeInsets.symmetric(horizontal: 32, vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  // SKOR RENK HESAPLAMA: 80+ Yeşil, 50-79 Turuncu, <50 Kırmızı
  Color _getScoreColor(int score) {
    if (score >= 80) return AppColors.accentGreen;
    if (score >= 50) return AppColors.accentOrange;
    return AppColors.error;
  }

  Widget _buildPremiumPlayerCard(MultiVideoPlayer player) {
    final bool hasAnalysis = player.aiSummaryReport != null &&
        player.aiSummaryReport!.isNotEmpty &&
        player.aiSummaryReport != 'Rapor oluşturulamadı';
    final int overall = player.overallRating;
    final Color scoreColor = hasAnalysis ? _getScoreColor(overall) : Colors.grey;

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PlayerStatsScreen(player: player, onAnalysisComplete: _loadMyPlayers),
        ),
      ).then((_) => _loadMyPlayers()),
      child: Container(
        margin: EdgeInsets.only(bottom: 24),
        decoration: BoxDecoration(
          color: Color(0xFF10161F),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: scoreColor.withOpacity(0.25), width: 1.5),
          boxShadow: [
            BoxShadow(color: scoreColor.withOpacity(0.12), blurRadius: 24, spreadRadius: 2),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ─── BAŞLIK SATIRI ─────────────────────────────────────
            Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: Row(
                children: [
                  // Pozisyon rozeti
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: scoreColor.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: scoreColor.withOpacity(0.4)),
                    ),
                    child: Text(
                      player.position,
                      style: TextStyle(color: scoreColor, fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          player.name,
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17),
                        ),
                        Text(
                          '${player.videos.where((v) => v.isUploaded).length}/3 video · ${player.age} yaş',
                          style: TextStyle(color: Colors.white38, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  // Overall dairesel gösterge
                  _buildCircularScore(overall, scoreColor),
                ],
              ),
            ),

            SizedBox(height: 20),

            // ─── 6 METRİK GRID ─────────────────────────────────────
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: _buildSixMetricGrid(player, hasAnalysis),
            ),

            SizedBox(height: 16),

            // ─── AI SCOUT RAPOR KARTI ──────────────────────────────
            _buildScoutReportCard(player, hasAnalysis),

            // ─── ANALİZ BAŞLAT BUTONU (Analiz yoksa) ─────────────────
            if (!hasAnalysis && player.videos.length >= 3)
              Padding(
                padding: EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _startAnalysisForPlayer(player),
                    icon: Icon(Icons.auto_awesome, color: Colors.black),
                    label: Text(
                      'AI Analizi Başlat',
                      style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accentGreen,
                      foregroundColor: Colors.black,
                      padding: EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ),

            SizedBox(height: 4),
          ],
        ),
      ),
    );
  }

  Future<void> _startAnalysisForPlayer(MultiVideoPlayer player) async {
    try {
      // Analiz başlat
      final result = await MultiUploadService.finalizePlayer(player.id);

      if (!mounted) return;
      if (!result.success) {
        await showAnalysisFinalizeDialog(
          context: context,
          result: result,
          onRetry: () => _startAnalysisForPlayer(player),
          onAnalysisComplete: _loadMyPlayers,
        );
        return;
      }

      _showNotification('✅ Analiz tamamlandı!', ScoutiqColors.success);
      _loadMyPlayers();

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PlayerStatsScreen(
            player: result.player,
            onAnalysisComplete: _loadMyPlayers,
          ),
        ),
      );
    } catch (e) {
      _showNotification('❌ Analiz başlatılamadı: $e', ScoutiqColors.error);
    }
  }

  void _showNotification(String message, Color color) {
    // Bildirim ayarı kontrolü
    _shouldShowNotification().then((enabled) {
      if (enabled) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message), backgroundColor: color),
        );
      }
    });
  }

  Future<bool> _shouldShowNotification() async {
    return AppSettings.areNotificationsEnabled();
  }

  Widget _buildCircularScore(int score, Color color) {
    return SizedBox(
      width: 64,
      height: 64,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 64,
            height: 64,
            child: CircularProgressIndicator(
              value: score / 100,
              strokeWidth: 5,
              backgroundColor: color.withOpacity(0.15),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$score',
                style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 18),
              ),
              Text('GENEL', style: TextStyle(color: Colors.white38, fontSize: 8)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSixMetricGrid(MultiVideoPlayer player, bool hasAnalysis) {
    final six = player.fifaSix;
    final metrics = [
      {'label': 'Hız',       'value': six.pace,       'icon': Icons.speed},
      {'label': 'Şut',       'value': six.finishing,  'icon': Icons.sports_soccer},
      {'label': 'Pas',       'value': six.passing,    'icon': Icons.swap_horiz},
      {'label': 'Dripling',  'value': six.dribbling,  'icon': Icons.control_camera},
      {'label': 'Defans',    'value': six.defending,  'icon': Icons.shield_outlined},
      {'label': 'Fizik',     'value': six.strength,   'icon': Icons.fitness_center},
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        childAspectRatio: 1.55,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: 6,
      itemBuilder: (context, i) {
        final m = metrics[i];
        final int? raw = hasAnalysis ? m['value'] as int? : null;
        final int val = (raw != null && raw > 0) ? raw : player.overallRating;
        final Color c = _getScoreColor(val);

        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [c.withOpacity(0.18), c.withOpacity(0.06)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: c.withOpacity(0.35), width: 1),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(m['icon'] as IconData, color: c, size: 18),
              SizedBox(height: 4),
              Text('$val', style: TextStyle(color: c, fontWeight: FontWeight.bold, fontSize: 17)),
              Text(
                m['label'] as String,
                style: TextStyle(color: Colors.white38, fontSize: 10),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildScoutReportCard(MultiVideoPlayer player, bool hasAnalysis) {
    final report = player.aiSummaryReport;
    final hasReport = hasAnalysis && report != null && report.isNotEmpty;
    final Color accentColor = const Color(0xFF9C6FDE); // purple

    return Container(
      margin: EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: accentColor.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accentColor.withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.psychology_outlined, color: accentColor, size: 18),
              SizedBox(width: 8),
              Text(
                'AI Scout Değerlendirmesi',
                style: TextStyle(color: accentColor, fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ],
          ),
          SizedBox(height: 10),
          if (!hasReport)
            Row(
              children: [
                Icon(Icons.videocam_off_outlined, color: Colors.white30, size: 16),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Henüz analiz yapılmadı. Videolarınızı yükleyin.',
                    style: TextStyle(color: Colors.white38, fontSize: 12, fontStyle: FontStyle.italic),
                  ),
                ),
              ],
            )
          else ...[
            Text(
              report!,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.6),
            ),
            SizedBox(height: 10),
            GestureDetector(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PlayerStatsScreen(player: player, onAnalysisComplete: _loadMyPlayers),
                ),
              ).then((_) => _loadMyPlayers()),
              child: Row(
                children: [
                  Text(
                    'Devamını Gör',
                    style: TextStyle(color: accentColor, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  SizedBox(width: 4),
                  Icon(Icons.arrow_forward_ios, color: accentColor, size: 11),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Eski _buildStatsGrid ve _buildPlayerStatCard kaldırıldı
}

class MyVideosScreen extends StatefulWidget {
  const MyVideosScreen({super.key});

  @override
  State<MyVideosScreen> createState() => _MyVideosScreenState();
}

class _MyVideosScreenState extends State<MyVideosScreen> {
  List<MultiVideoPlayer> players = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadMyVideos();
  }

  Future<void> _loadMyVideos() async {
    try {
      final myPlayers = (await MultiUploadService.listMyAnalyses())
          .where((p) => p.videos.any((v) => v.isUploaded))
          .toList();
      
      setState(() {
        players = myPlayers;
        isLoading = false;
      });
    } catch (e) {
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Yüklediğim Videolar',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: isLoading
          ? Center(child: CircularProgressIndicator(color: AppColors.accentGreen))
          : players.isEmpty
              ? _buildEmptyState()
              : _buildVideoList(),
    );
  }

  Widget _buildEmptyState() {
    return ScoutiqEmptyState(
      icon: Icons.video_library_outlined,
      title: 'Henüz video yüklemediniz',
      message: 'Yüklediğin maç özetleri burada listelenir.',
      actionLabel: 'Video Yükle',
      onAction: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => MultiUploadScreen()),
        );
      },
    );
  }

  Widget _buildVideoList() {
    return ListView.builder(
      padding: EdgeInsets.all(16),
      itemCount: players.length,
      itemBuilder: (context, index) {
        final player = players[index];
        return _buildPlayerVideoCard(player);
      },
    );
  }

  Widget _buildPlayerVideoCard(MultiVideoPlayer player) {
    final sessionDate = formatSessionDateLabel(player);
    return ScoutiqCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(player.name, style: ScoutiqText.title(size: 15.5)),
                    if (sessionDate.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(sessionDate, style: ScoutiqText.body(size: 12.5)),
                    ],
                  ],
                ),
              ),
              ScoutiqTag(
                label: player.position,
                color: ScoutiqColors.primary,
                dense: true,
              ),
            ],
          ),
          const SizedBox(height: 14),
          // 3 Video durumu — yüklenmişse tıklayınca oynar
          Row(
            children: player.videos.map((video) {
              final canPlay = video.isUploaded && (video.url ?? '').isNotEmpty;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: canPlay
                          ? () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => VideoPlayerScreen(
                                    // 🔑 Key: Benzersiz URL = Flutter bu widget'ı SIFIRDAN oluşturur, recycle etmez
                                    key: ValueKey(video.url!),
                                    videoUrl: video.url!,
                                    title: video.skill ?? 'Slot ${video.slot}',
                                    subtitle: '${player.name} • ${player.position}',
                                  ),
                                ),
                              );
                            }
                          : null,
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: canPlay
                              ? ScoutiqColors.primary.withValues(alpha: 0.08)
                              : Colors.white.withValues(alpha: 0.03),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: canPlay
                                ? ScoutiqColors.primary.withValues(alpha: 0.28)
                                : ScoutiqColors.border,
                          ),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              canPlay
                                  ? Icons.play_circle_fill
                                  : Icons.videocam_off,
                              color: canPlay
                                  ? AppColors.accentGreen
                                  : AppColors.textMuted,
                              size: 28,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Slot ${video.slot}',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                            if (video.isUploaded && video.skill != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                video.skill!,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                ),
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                            if (canPlay) ...[
                              const SizedBox(height: 4),
                              const Text(
                                'İzle',
                                style: TextStyle(
                                  color: AppColors.accentGreen,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          if (!player.isComplete) ...[
            SizedBox(height: 12),
            LinearProgressIndicator(
              value: player.completionPercentage / 100,
              backgroundColor: AppColors.glassWhite,
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.accentGreen),
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
            ),
            SizedBox(height: 8),
            Text(
              '${player.videos.where((v) => v.isUploaded).length}/3 Video Yüklendi',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class WatchlistScreen extends StatefulWidget {
  const WatchlistScreen({super.key});

  @override
  State<WatchlistScreen> createState() => _WatchlistScreenState();
}

class _WatchlistScreenState extends State<WatchlistScreen> {
  List<MultiVideoPlayer> watchedPlayers = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadWatchedPlayers();
  }

  MultiVideoPlayer _playerFromFavorite(PlayerListItem p) {
    return MultiVideoPlayer(
      id: p.id,
      userId: p.userId ?? 0,
      name: p.name,
      age: p.age,
      position: p.position,
      positionCode: '',
      overallRating: p.overallRating,
      averageRating: 0,
      completionPercentage: 100,
      isComplete: true,
      videos: const [],
      skillScores: const {},
      aiStrengths: const [],
      aiImprovements: const [],
    );
  }

  Future<void> _loadWatchedPlayers() async {
    try {
      final myId = currentUserNotifier.value?.id ?? 0;
      final role = (currentUserNotifier.value?.role ?? '').toLowerCase();

      if (role == 'scout') {
        final lists = await BackendApi.fetchMyShortlists();
        final seen = <int>{};
        final favorites = <PlayerListItem>[];
        for (final sl in lists) {
          for (final item in sl.items) {
            final p = item.player;
            if (p != null && seen.add(p.id)) favorites.add(p);
          }
        }
        setState(() {
          watchedPlayers = favorites.map(_playerFromFavorite).toList();
          isLoading = false;
        });
        return;
      }

      final myPlayers = (await MultiUploadService.listMyAnalyses())
          .where((p) => p.isComplete)
          .toList();

      setState(() {
        watchedPlayers = myPlayers;
        isLoading = false;
      });
    } catch (e) {
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'İzleme Listem',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: isLoading
          ? Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : watchedPlayers.isEmpty
              ? _buildEmptyState()
              : ListView.builder(
                  padding: EdgeInsets.all(16),
                  itemCount: watchedPlayers.length,
                  itemBuilder: (context, index) {
                    final player = watchedPlayers[index];
                    return _buildWatchCard(player);
                  },
                ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.visibility_outlined, size: 80, color: AppColors.textMuted),
          SizedBox(height: 16),
          Text(
            'İzleme listeniz boş',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 8),
          Text(
            (currentUserNotifier.value?.role ?? '').toLowerCase() == 'scout'
                ? 'Favorilere eklediğiniz oyuncular burada görünür'
                : 'Analizi tamamlanan profilleriniz burada listelenir',
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 14,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildWatchCard(MultiVideoPlayer player) {
    return Container(
      margin: EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.accentBlue.withOpacity(0.3),
                  AppColors.accentBlue.withOpacity(0.1),
                ],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                player.name.substring(0, 1).toUpperCase(),
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppColors.accentBlue,
                ),
              ),
            ),
          ),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  player.name,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  '${player.position} • OVR: ${player.overallRating}',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.star, size: 14, color: AppColors.accentYellow),
                    SizedBox(width: 4),
                    Text(
                      '${player.averageRating.toStringAsFixed(1)} ortalama',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(Icons.visibility, color: AppColors.primary),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PlayerStatsScreen(player: player),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class AnalysisHistoryScreen extends StatefulWidget {
  const AnalysisHistoryScreen({super.key});

  @override
  State<AnalysisHistoryScreen> createState() => _AnalysisHistoryScreenState();
}

class _AnalysisHistoryScreenState extends State<AnalysisHistoryScreen> {
  List<MultiVideoPlayer> analyzedPlayers = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAnalyses();
  }

  Future<void> _loadAnalyses() async {
    try {
      final role = (currentUserNotifier.value?.role ?? '').toLowerCase();
      List<MultiVideoPlayer> myCompleted;
      if (role == 'scout') {
        final players = await MultiUploadService.listPlayers();
        myCompleted = players
            .where((p) =>
                p.analysisCompleted ||
                p.isComplete ||
                p.analysisFailed ||
                p.analysisProcessing)
            .toList();
      } else {
        myCompleted = (await MultiUploadService.listMyAnalyses())
            .where((p) => p.isComplete || p.analysisStatus != null)
            .toList();
      }
      myCompleted.sort((a, b) {
        final da = a.updatedAt ?? a.createdAt ?? '';
        final db = b.updatedAt ?? b.createdAt ?? '';
        return db.compareTo(da);
      });

      setState(() {
        analyzedPlayers = myCompleted;
        isLoading = false;
      });
    } catch (e) {
      setState(() => isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Analizler yüklenemedi: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10nScope.of(context);
    
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          l.analysisHistory,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: isLoading
          ? Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : analyzedPlayers.isEmpty
              ? _buildEmptyState()
              : ListView.builder(
                  padding: EdgeInsets.all(16),
                  itemCount: analyzedPlayers.length,
                  itemBuilder: (context, index) {
                    final player = analyzedPlayers[index];
                    return _buildAnalysisCard(player);
                  },
                ),
    );
  }

  String _formatAnalysisDate(String iso) {
    try {
      final d = DateTime.parse(iso).toLocal();
      return '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year} '
          '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return iso;
    }
  }

  Widget _analysisStatusChip(MultiVideoPlayer player) {
    final (label, color) = switch (player.analysisStatus) {
      'completed' => ('Tamamlandı', AppColors.accentGreen),
      'failed' => ('Başarısız', AppColors.error),
      'processing' || 'pending' => ('İşleniyor', AppColors.accentBlue),
      _ when player.isComplete && player.overallRating > 0 =>
        ('Tamamlandı', AppColors.accentGreen),
      _ => ('Hazır', AppColors.textMuted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.history_rounded, size: 80, color: AppColors.textMuted),
          SizedBox(height: 16),
          Text(
            'Henüz analiz kaydı yok',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Videolarınızı yükleyip analiz tamamlayın',
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnalysisCard(MultiVideoPlayer player) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PlayerStatsScreen(player: player),
          ),
        );
      },
      child: Container(
        margin: EdgeInsets.only(bottom: 12),
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.glassBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.primary.withOpacity(0.3),
                    AppColors.primary.withOpacity(0.1),
                  ],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(
                  player.name.substring(0, 1).toUpperCase(),
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
            SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    player.name,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    '${displayPositionLabel(position: player.position, recommendedPosition: player.recommendedPosition, analysisVersion: player.analysisVersion)} • ${player.age} yaş • OVR: ${player.overallRating}',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if (player.updatedAt != null) ...[
                    SizedBox(height: 4),
                    Text(
                      _formatAnalysisDate(player.updatedAt!),
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                  SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _analysisStatusChip(player),
                      if (player.analysisCompleted &&
                          !player.discoverVisible)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.textMuted.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'Keşfet arşivi',
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (player.aiSummaryReport != null) ...[
                    SizedBox(height: 8),
                    Text(
                      player.aiSummaryReport!.substring(
                        0, 
                        player.aiSummaryReport!.length > 60 
                            ? 60 
                            : player.aiSummaryReport!.length
                      ) + '...',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
