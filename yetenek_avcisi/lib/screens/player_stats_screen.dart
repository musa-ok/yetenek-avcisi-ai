import 'package:yetenek_avcisi/app_services.dart';
import 'package:yetenek_avcisi/widgets/design/moments_list.dart';
import 'package:yetenek_avcisi/widgets/design/scoutiq_ui.dart';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:yetenek_avcisi/core/constants/app_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import '../services/multi_upload_service.dart';
import '../core/utils/fifa_six_stats.dart';
import '../widgets/analysis_finalize_dialog.dart';
import '../widgets/slot_breakdown_card.dart';
import 'fullscreen_multi_video_player.dart';
import 'package:yetenek_avcisi/widgets/design/development_line_chart.dart';
import 'package:yetenek_avcisi/core/theme/scoutiq_theme.dart';
import 'package:yetenek_avcisi/core/utils/position_display.dart';

class PlayerStatsScreen extends StatefulWidget {
  final MultiVideoPlayer player;
  final VoidCallback? onAnalysisComplete;

  const PlayerStatsScreen({
    super.key,
    required this.player,
    this.onAnalysisComplete,
  });

  @override
  State<PlayerStatsScreen> createState() => _PlayerStatsScreenState();
}

class _PlayerStatsScreenState extends State<PlayerStatsScreen> {
  final GlobalKey _fifaCardKey = GlobalKey();
  bool _isSharing = false;
  bool _isAnalyzing = false;
  late MultiVideoPlayer _player;
  bool _editingPosition = false;
  bool _confirmingPosition = false;

  /// Bu güvenin altındaki AI mevki önerisi kullanıcı onayına sunulur.
  static const int _lowConfidence = 60;

  /// Backend `POSITIONS` listesiyle aynı adlar.
  static const List<String> _confirmablePositions = [
    'Kaleci',
    'Stoper',
    'Bek',
    'Defans',
    'CDM/CM',
    'Orta Saha',
    'On Numara',
    'Kanat',
    'Forvet',
  ];
  Map<String, List<StatHistoryPoint>> _historySeries = const {};

  @override
  void initState() {
    super.initState();
    _player = widget.player;
    _refreshFromServer();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    try {
      final all = await MultiUploadService.listMyAnalyses();
      if (!mounted) return;
      setState(() => _historySeries = buildStatHistorySeries(all));
    } catch (_) {}
  }

  Future<void> _refreshFromServer() async {
    try {
      final fresh = await MultiUploadService.getPlayerDetail(_player.id);
      if (mounted) setState(() => _player = fresh);
    } catch (_) {}
  }

  Future<void> _startAnalysis() async {
    if (_isAnalyzing) return;
    setState(() => _isAnalyzing = true);

    try {
      final result = _player.isHighlightAnalysis
          ? await MultiUploadService.finalizeHighlightPlayer(_player.id)
          : await MultiUploadService.finalizePlayer(_player.id);

      if (!mounted) return;
      if (!result.success) {
        setState(() => _isAnalyzing = false);
        await showAnalysisFinalizeDialog(
          context: context,
          result: result,
          onRetry: _startAnalysis,
          onAnalysisComplete: widget.onAnalysisComplete,
        );
        if (result.partial) {
          setState(() => _player = result.player);
        }
        return;
      }

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => PlayerStatsScreen(
            player: result.player,
            onAnalysisComplete: widget.onAnalysisComplete,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isAnalyzing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Analiz başlatılamadı: $e'),
            backgroundColor: ScoutiqColors.errorContainer,
            action: SnackBarAction(
              label: 'Tekrar',
              textColor: Colors.white,
              onPressed: _startAnalysis,
            ),
          ),
        );
      }
    }
  }

  Widget _buildAnalysisErrorBanner() {
    if (!_player.analysisFailed && _player.analysisError == null) {
      return const SizedBox.shrink();
    }
    return ScoutiqCard(
      margin: const EdgeInsets.only(bottom: 16),
      color: ScoutiqColors.errorContainer.withValues(alpha: 0.55),
      borderColor: ScoutiqColors.error.withValues(alpha: 0.35),
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: ScoutiqColors.error,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'Analiz tamamlanamadı',
                style: ScoutiqText.title(size: 15, color: ScoutiqColors.error),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _player.analysisError ?? 'Bilinmeyen hata',
            style: ScoutiqText.body(size: 13.5),
          ),
          const SizedBox(height: 12),
          ScoutiqGhostButton(
            label: 'Tekrar Dene',
            icon: Icons.refresh_rounded,
            onTap: _isAnalyzing ? null : _startAnalysis,
          ),
        ],
      ),
    );
  }

  Widget _buildStartAnalysisButton(BuildContext context) {
    return ScoutiqCard(
      gradient: ScoutiqGradients.hero,
      borderColor: ScoutiqColors.primary.withValues(alpha: 0.22),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                color: ScoutiqColors.primary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text('AI Analizi', style: ScoutiqText.title(size: 16)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _player.isHighlightAnalysis
                ? 'Maç özeti videosu için AI analizi başlatın.'
                : 'Yüklediğiniz videolar için AI scout analizi başlatın.',
            style: ScoutiqText.body(size: 14),
          ),
          const SizedBox(height: 16),
          ScoutiqPrimaryButton(
            label: _isAnalyzing ? 'Analiz ediliyor…' : 'Analizi Başlat',
            icon: Icons.play_arrow_rounded,
            loading: _isAnalyzing,
            onTap: _startAnalysis,
          ),
        ],
      ),
    );
  }

  Future<void> _shareFifaCard() async {
    if (_isSharing) return;
    setState(() => _isSharing = true);
    
    final Size screen = MediaQuery.of(this.context).size;
    final Rect origin = Rect.fromLTWH(screen.width - 60, 60, 44, 44);
    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(this.context);

    try {
      final ctx = _fifaCardKey.currentContext;
      if (ctx == null) throw Exception('FIFA kartı hazır değil');
      final renderObject = ctx.findRenderObject() as RenderRepaintBoundary;
      await WidgetsBinding.instance.endOfFrame;

      final ui.Image image = await renderObject.toImage(pixelRatio: 3.0);
      final ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final Uint8List pngBytes = byteData!.buffer.asUint8List();

      final Directory tempDir = await getTemporaryDirectory();
      final File file = File('${tempDir.path}/fifa_card_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(pngBytes);

      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/png')],
        text: '🎮 ${_player.name} - Puan: ${_player.overallRating}/100\n${AppConstants.appName} ile analiz edildi!',
        sharePositionOrigin: origin,
      );
    } catch (e) {
      messenger?.showSnackBar(SnackBar(content: Text('Paylaşım hatası: $e'), backgroundColor: ScoutiqColors.errorContainer));
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  void _openVideos({Duration? startAt}) {
    final List<String> videoUrls = [];
    if (_player.highlightVideoUrl != null &&
        _player.highlightVideoUrl!.isNotEmpty) {
      videoUrls.add(_player.highlightVideoUrl!);
    }
    for (final v in _player.videos) {
      final url = v.url;
      if (url != null && url.isNotEmpty && !videoUrls.contains(url)) {
        videoUrls.add(url);
      }
    }

    if (videoUrls.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Oynatılacak video bulunamadı.')),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FullscreenMultiVideoPlayer(
          videoUrls: videoUrls,
          playerName: _player.name,
          startAt: startAt,
          moments: _player.moments,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _player;
    final needsAnalysis =
        (p.aiSummaryReport == null || p.aiSummaryReport!.isEmpty) &&
            p.isComplete &&
            !p.isLegacySlotAnalysis;
    final hasTags = p.aiStrengths.isNotEmpty || p.aiImprovements.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () {
            widget.onAnalysisComplete?.call();
            Navigator.of(context).pop();
          },
        ),
        titleSpacing: 0,
        title: const Text('Yetenek Analizi'),
        actions: [
          IconButton(
            tooltip: 'Paylaş',
            icon: _isSharing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.ios_share_rounded),
            onPressed: _isSharing ? null : _shareFifaCard,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildAnalysisErrorBanner(),
              if (p.isLegacySlotAnalysis) _buildArchiveBadge(),
              RepaintBoundary(
                key: _fifaCardKey,
                child: _buildFifaCard(context),
              ),
              if (p.isHighlightAnalysis) ...[
                const SizedBox(height: 10),
                Text(
                  p.skillScores['primary_focus'] != null
                      ? 'Yalnızca videoda gözlemlenen alanlar puanlandı (${p.skillScores['primary_focus']}).'
                      : 'Yalnızca videoda gözlemlenen alanlar puanlandı; ölçülmeyenler “—” ile gösterilir.',
                  style: ScoutiqText.body(
                    size: 12.5,
                    color: ScoutiqColors.textMuted,
                  ),
                ),
              ],
              if (needsAnalysis) ...[
                const SizedBox(height: 16),
                _buildStartAnalysisButton(context),
              ],
              if (p.hasRecommendedPosition) ...[
                const SizedBox(height: 16),
                _buildPositionRecommendation(),
              ],
              if (hasTags) ...[
                const SizedBox(height: 16),
                _buildStrengthsAndImprovements(context),
              ],
              if (p.moments.isNotEmpty) ...[
                const SizedBox(height: 16),
                MomentsCard(
                  moments: p.moments,
                  onOpen: (m) => _openVideos(startAt: m.position),
                ),
              ],
              if (_historySeries.isNotEmpty) ...[
                const SizedBox(height: 16),
                DevelopmentLineChart(seriesByStat: _historySeries),
              ],
              if (_buildScoutEvaluationSection(context) case final Widget w) ...[
                const SizedBox(height: 16),
                w,
              ],
              const SizedBox(height: 16),
              ScoutiqGhostButton(
                expanded: true,
                icon: Icons.play_circle_outline_rounded,
                label: p.isHighlightAnalysis
                    ? 'Maç özeti videosunu izle'
                    : 'Yetenek videolarını izle',
                onTap: _openVideos,
              ),
              if (!p.isHighlightAnalysis) ...[
                const SizedBox(height: 24),
                _buildVideoAnalysis(context),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildArchiveBadge() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Align(
        alignment: Alignment.centerLeft,
        child: const ScoutiqTag(
          label: 'Eski analiz (3 test) — salt okunur arşiv',
          icon: Icons.inventory_2_outlined,
          color: ScoutiqColors.warning,
        ),
      ),
    );
  }

  Widget _buildPositionRecommendation() {
    final compat = displayPositionLabel(
      position: _player.position,
      recommendedPosition: _player.recommendedPosition,
      analysisVersion: _player.analysisVersion ?? _player.analysisType,
      analysisType: _player.analysisType,
    );
    final confidence = _player.recommendedPositionConfidence;
    return ScoutiqCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: ScoutiqColors.secondary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.my_location_rounded,
                  color: ScoutiqColors.secondary,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mevki uyumu',
                      style: ScoutiqText.body(size: 12.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      compat,
                      style: ScoutiqText.title(
                        size: 18,
                        weight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              if (confidence != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '%$confidence',
                      style: ScoutiqText.numeric(
                        size: 26,
                        color: ScoutiqColors.secondary,
                      ),
                    ),
                    Text('güven', style: ScoutiqText.body(size: 11.5)),
                  ],
                ),
            ],
          ),
          if (confidence != null) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: (confidence / 100).clamp(0.0, 1.0),
                minHeight: 5,
                color: ScoutiqColors.secondary,
                backgroundColor: ScoutiqColors.surfaceLight,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            _player.positionRationale ??
                'Kesin mevki değil; videoya göre AI uyum önerisi.',
            style: ScoutiqText.body(size: 13),
          ),
          ..._buildPositionConfirmation(confidence),
        ],
      ),
    );
  }

  /// AI önerisinden emin değilse (güven < %60) oyuncudan mevkisini onaylamasını ister.
  List<Widget> _buildPositionConfirmation(int? confidence) {
    final isOwner = currentUserNotifier.value?.id == _player.userId;
    if (!isOwner || _player.isLegacySlotAnalysis) return const [];

    final confirmed = _player.positionSource == 'user_confirmed';
    final lowConfidence = confidence != null && confidence < _lowConfidence;
    if (confirmed && !_editingPosition) {
      return [
        const SizedBox(height: 12),
        Row(
          children: [
            const ScoutiqTag(
              label: 'Mevkiyi sen onayladın',
              icon: Icons.verified_outlined,
              color: ScoutiqColors.primary,
              dense: true,
            ),
            const Spacer(),
            TextButton(
              onPressed: () => setState(() => _editingPosition = true),
              child: const Text('Değiştir'),
            ),
          ],
        ),
      ];
    }
    if (!lowConfidence && !_editingPosition) {
      return [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => setState(() => _editingPosition = true),
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              foregroundColor: ScoutiqColors.textSecondary,
            ),
            child: const Text('Mevkim farklı'),
          ),
        ),
      ];
    }

    return [
      const SizedBox(height: 14),
      const Divider(),
      const SizedBox(height: 12),
      Text(
        lowConfidence
            ? 'AI bu öneriden emin değil. Oynadığın mevkiyi seç:'
            : 'Oynadığın mevkiyi seç:',
        style: ScoutiqText.label(
          size: 13,
          color: lowConfidence
              ? ScoutiqColors.warning
              : ScoutiqColors.textPrimary,
        ),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final position in _confirmablePositions)
            ChoiceChip(
              label: Text(position),
              selected: _player.position == position && confirmed,
              showCheckmark: false,
              onSelected: _confirmingPosition
                  ? null
                  : (_) => _confirmPosition(position),
            ),
        ],
      ),
      if (_confirmingPosition) ...[
        const SizedBox(height: 10),
        const LinearProgressIndicator(minHeight: 2),
      ],
    ];
  }

  Future<void> _confirmPosition(String position) async {
    setState(() => _confirmingPosition = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final updated = await MultiUploadService.confirmHighlightPosition(
        playerId: _player.id,
        position: position,
      );
      if (!mounted) return;
      setState(() {
        _player = updated;
        _editingPosition = false;
      });
      widget.onAnalysisComplete?.call();
      messenger.showSnackBar(
        SnackBar(content: Text('Mevkin $position olarak kaydedildi.')),
      );
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Mevki kaydedilemedi. Lütfen tekrar deneyin.'),
          backgroundColor: ScoutiqColors.errorContainer,
        ),
      );
    } finally {
      if (mounted) setState(() => _confirmingPosition = false);
    }
  }

  /// Rapor ya da puan yoksa `null` döner.
  Widget? _buildScoutEvaluationSection(BuildContext context) {
    final hasComment =
        _player.aiSummaryReport != null && _player.aiSummaryReport!.isNotEmpty;
    final hasScores = _player.slotBreakdown.isNotEmpty;
    if (!hasComment && !hasScores) return null;

    return ScoutiqCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: ScoutiqColors.primary.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: ScoutiqColors.primary,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Scout Değerlendirmesi',
                      style: ScoutiqText.title(size: 16),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _player.isHighlightAnalysis
                          ? 'Tek video analizi — özet scout raporu'
                          : '3 videonun genel değerlendirmesi',
                      style: ScoutiqText.body(size: 12.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (hasComment) ...[
            const SizedBox(height: 14),
            Text(
              _player.aiSummaryReport!,
              style: ScoutiqText.body(
                size: 14.5,
                color: ScoutiqColors.textPrimary.withValues(alpha: 0.86),
                height: 1.6,
              ),
            ),
          ],
          if (hasScores && !_player.isHighlightAnalysis) ...[
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 14),
            Text('Scout Puanları', style: ScoutiqText.title(size: 14)),
            const SizedBox(height: 8),
            SlotBreakdownCard(
              breakdown: _player.slotBreakdown,
              embedded: true,
              showHeader: false,
            ),
          ],
        ],
      ),
    );
  }

  Color _getScoreColor(int score) => StatColorScale.colorFor(score);

  Widget _buildFifaCard(BuildContext context) {
    final overallScore = _player.overallRating;
    final bool hasAnalysis = _player.aiSummaryReport != null &&
        _player.aiSummaryReport!.isNotEmpty;
    final compat = displayPositionLabel(
      position: _player.position,
      recommendedPosition: _player.recommendedPosition,
      analysisVersion: _player.analysisVersion ?? _player.analysisType,
      analysisType: _player.analysisType,
    );

    final six = _player.fifaSix;
    final skills = <({String label, int? value})>[
      (label: 'Hız', value: six.pace),
      (label: 'Şut', value: six.finishing),
      (label: 'Pas', value: six.passing),
      (label: 'Dripling', value: six.dribbling),
      (label: 'Defans', value: six.defending),
      (label: 'Fizik', value: six.strength),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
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
              OvrDial(
                value: hasAnalysis ? overallScore : null,
                size: 124,
                label: 'GENEL',
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _player.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ScoutiqText.display(size: 23),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (compat.trim().isNotEmpty)
                          ScoutiqTag(
                            label: compat,
                            icon: Icons.sports_soccer_rounded,
                            color: ScoutiqColors.primary,
                            dense: true,
                          ),
                        ScoutiqTag(label: '${_player.age} yaş', dense: true),
                      ],
                    ),
                  ],
                ),
              ),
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
                  for (final s in skills)
                    SizedBox(
                      width: w,
                      child: ScoutiqStatCell(
                        label: s.label,
                        value: hasAnalysis ? s.value : null,
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildVideoAnalysis(BuildContext context) {
    final uploadedVideos = _player.videos.where((v) => v.isUploaded).toList();
    if (uploadedVideos.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ScoutiqSectionHeader(title: 'Detaylı Yetenek Skorları'),
        const SizedBox(height: 12),
        for (final video in uploadedVideos)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _buildVideoProgressCard(
              video.skill ?? 'Yetenek',
              _scoreForVideo(video),
            ),
          ),
      ],
    );
  }

  int _scoreForVideo(VideoInfo video) {
    final skill = (video.skill ?? '').toLowerCase();
    if (skill.contains('şut') || skill.contains('bitir')) return _player.finishing ?? 0;
    if (skill.contains('dripl') || skill.contains('top')) return _player.dribbling ?? 0;
    if (skill.contains('hız') || skill.contains('sürat')) return _player.pace ?? 0;
    if (skill.contains('pas')) return _player.passing ?? 0;
    if (skill.contains('defans')) return _player.defending ?? 0;
    if (skill.contains('fizik') || skill.contains('güç')) return _player.strength ?? 0;
    return _player.overallRating;
  }

  Widget _buildVideoProgressCard(String title, int score) {
    final color = _getScoreColor(score);
    return ScoutiqCard(
      onTap: _openVideos,
      radius: 18,
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: ScoutiqText.title(size: 14.5)),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: (score / 100).clamp(0.0, 1.0),
                    minHeight: 5,
                    color: color,
                    backgroundColor: ScoutiqColors.surfaceLight,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Text('$score', style: ScoutiqText.numeric(size: 24, color: color)),
          const SizedBox(width: 8),
          const Icon(
            Icons.play_circle_outline_rounded,
            color: ScoutiqColors.textMuted,
            size: 20,
          ),
        ],
      ),
    );
  }

  Widget _buildStrengthsAndImprovements(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTagCard(
            'Güçlü Yönler',
            _player.aiStrengths,
            ScoutiqColors.primary,
            Icons.north_east_rounded,
          ),
          const SizedBox(width: 10),
          _buildTagCard(
            'Gelişim Alanları',
            _player.aiImprovements,
            ScoutiqColors.warning,
            Icons.flag_outlined,
          ),
        ],
      ),
    );
  }

  Widget _buildTagCard(String title, List<String> items, Color color, IconData icon) {
    return Expanded(
      child: ScoutiqCard(
        onTap: () => _showDetailDialog(title, items, color, icon),
        radius: 18,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 16),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ScoutiqText.label(size: 12.5, color: color),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (items.isEmpty)
              Text('—', style: ScoutiqText.body(size: 13))
            else
              for (final e in items.take(3))
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Text(
                    e,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ScoutiqText.body(
                      size: 13,
                      color: ScoutiqColors.textPrimary,
                      height: 1.3,
                    ),
                  ),
                ),
            if (items.length > 3)
              Text(
                'Tümünü gör',
                style: ScoutiqText.label(size: 12, color: color),
              ),
          ],
        ),
      ),
    );
  }

  void _showDetailDialog(String title, List<String> items, Color color, IconData icon) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(title)),
          ],
        ),
        content: items.isEmpty
            ? const Text('Veri bulunamadı.')
            : SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final e in items)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 7, right: 10),
                              child: Container(
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                e,
                                style: ScoutiqText.body(
                                  size: 14,
                                  color: ScoutiqColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Kapat'),
          ),
        ],
      ),
    );
  }
}
