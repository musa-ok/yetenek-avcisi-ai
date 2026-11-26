import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:yetenek_avcisi/core/settings/app_settings.dart';
import 'package:yetenek_avcisi/core/theme/scoutiq_theme.dart';
import 'package:yetenek_avcisi/services/multi_upload_service.dart';
import 'package:yetenek_avcisi/widgets/design/scoutiq_buttons.dart';
import 'package:yetenek_avcisi/widgets/design/scoutiq_card.dart';
import 'package:yetenek_avcisi/screens/player_stats_screen.dart';

/// Tek maç özeti (highlight) yükleme ve AI analiz akışı.
class HighlightUploadScreen extends StatefulWidget {
  const HighlightUploadScreen({super.key, this.forceNew = false});

  final bool forceNew;

  @override
  State<HighlightUploadScreen> createState() => _HighlightUploadScreenState();
}

class _HighlightUploadScreenState extends State<HighlightUploadScreen> {
  MultiVideoPlayer? _player;
  File? _pickedFile;
  bool _loading = false;
  bool _uploading = false;
  bool _analyzing = false;
  String? _error;

  /// 0–1; yükleme yokken null.
  double? _progress;
  UploadCancelToken? _cancelToken;

  @override
  void initState() {
    super.initState();
    _initSession();
  }

  Future<void> _initSession() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await MultiUploadService.createHighlightSession();
      if (!mounted) return;
      setState(() {
        _player = p;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _friendlyError(e);
        _loading = false;
      });
    }
  }

  Future<void> _pickVideo() async {
    final network = await AppSettings.uploadNetworkStatus();
    if (!network.allowed) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Wi-Fi veya mobil veri yüklemesini ayarlardan açın.'),
        ),
      );
      return;
    }

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(
                  Icons.photo_library_outlined,
                  color: ScoutiqColors.primary,
                ),
                title: const Text('Galeriden seç'),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
              ListTile(
                leading: const Icon(
                  Icons.videocam_outlined,
                  color: ScoutiqColors.primary,
                ),
                title: const Text('Kamera'),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null) return;

    File? file;
    final picker = ImagePicker();
    final clip = await picker.pickVideo(
      source: source,
      maxDuration: const Duration(minutes: 4),
    );
    if (clip != null) file = File(clip.path);

    if (file == null || _player == null) return;

    final token = UploadCancelToken();
    setState(() {
      _uploading = true;
      _error = null;
      _progress = 0;
      _cancelToken = token;
    });
    try {
      final updated = await MultiUploadService.uploadHighlightVideo(
        playerId: _player!.id,
        videoFile: file,
        cancelToken: token,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (!mounted) return;
      setState(() {
        _player = updated;
        _pickedFile = file;
      });
    } on UploadCancelledException {
      // Kullanıcı vazgeçti; hata gösterme.
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _friendlyError(e));
    } finally {
      if (mounted) {
        setState(() {
          _uploading = false;
          _progress = null;
          _cancelToken = null;
        });
      }
    }
  }

  /// Analizi başlatır ve ana sayfaya döner; sonuç bildirimle ve ana
  /// sayfadaki "Analizin sürüyor" kartıyla takip edilir.
  Future<void> _runAnalysis() async {
    if (_player == null || _analyzing) return;
    setState(() {
      _analyzing = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final status = await MultiUploadService.startHighlightAnalysis(_player!.id);
      if (!mounted) return;
      if (status == 'completed') {
        final fresh = await MultiUploadService.getPlayerDetail(_player!.id);
        if (!mounted) return;
        navigator.pushReplacement(
          MaterialPageRoute(builder: (_) => PlayerStatsScreen(player: fresh)),
        );
        return;
      }
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Analiz başladı. Bitince bildirim alacaksın.'),
          duration: Duration(seconds: 4),
        ),
      );
      navigator.pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _friendlyError(e);
        _analyzing = false;
      });
    }
  }

  static String _friendlyError(Object error) {
    final text = error.toString().trim();
    return text.startsWith('Exception: ')
        ? text.substring('Exception: '.length)
        : text;
  }

  @override
  Widget build(BuildContext context) {
    final ready = _player?.isComplete == true;
    final step = _analyzing ? 2 : (ready ? 1 : 0);

    return Scaffold(
      appBar: AppBar(titleSpacing: 0, title: const Text('Maç Özeti Yükle')),
      bottomNavigationBar: _loading
          ? null
          : SafeArea(
              minimum: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: ScoutiqPrimaryButton(
                  label: _analyzing ? 'Analiz ediliyor…' : 'AI Analizi Başlat',
                  icon: Icons.auto_awesome_rounded,
                  loading: _analyzing,
                  onTap: (ready && !_analyzing) ? _runAnalysis : null,
                ),
              ),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Tek video, tam analiz',
                    style: ScoutiqText.display(size: 28),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '3–4 dakikalık maç özeti videonu yükle. Yapay zeka yeteneklerini puanlar ve ideal mevki uyumunu önerir.',
                    style: ScoutiqText.body(size: 14.5),
                  ),
                  const SizedBox(height: 22),
                  _UploadSteps(current: step),
                  const SizedBox(height: 18),
                  _UploadDropZone(
                    ready: ready || _pickedFile != null,
                    uploading: _uploading,
                    progress: _progress,
                    onTap: (_uploading || _analyzing) ? null : _pickVideo,
                    onCancel: _uploading ? () => _cancelToken?.cancel() : null,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    ScoutiqCard(
                      radius: 16,
                      color: ScoutiqColors.errorContainer.withValues(alpha: 0.55),
                      borderColor: ScoutiqColors.error.withValues(alpha: 0.35),
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: ScoutiqColors.error,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _error!,
                              style: ScoutiqText.body(
                                size: 13.5,
                                color: ScoutiqColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  const _UploadTip(
                    icon: Icons.timer_outlined,
                    text: 'En fazla 4 dakika; en iyi anlarını bir araya getir.',
                  ),
                  const _UploadTip(
                    icon: Icons.center_focus_strong_outlined,
                    text: 'Sahada net göründüğün, kameranın seni takip ettiği görüntüleri seç.',
                  ),
                  const _UploadTip(
                    icon: Icons.insights_rounded,
                    text: 'Yalnızca videoda gözlemlenen özellikler puanlanır.',
                  ),
                ],
              ),
            ),
    );
  }
}

/// Yükle → Analiz → Sonuç adım göstergesi.
class _UploadSteps extends StatelessWidget {
  const _UploadSteps({required this.current});

  /// 0: video bekleniyor, 1: video hazır, 2: analiz sürüyor.
  final int current;

  @override
  Widget build(BuildContext context) {
    const labels = ['Video', 'AI analizi', 'Sonuç'];
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0)
            Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: i <= current
                      ? ScoutiqColors.primary
                      : ScoutiqColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          _UploadStepDot(
            index: i + 1,
            label: labels[i],
            done: i < current,
            active: i == current,
          ),
        ],
      ],
    );
  }
}

class _UploadStepDot extends StatelessWidget {
  const _UploadStepDot({
    required this.index,
    required this.label,
    required this.done,
    required this.active,
  });

  final int index;
  final String label;
  final bool done;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final on = done || active;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done
                ? ScoutiqColors.primary
                : active
                    ? ScoutiqColors.primary.withValues(alpha: 0.16)
                    : ScoutiqColors.surfaceLight,
            border: Border.all(
              color: on ? ScoutiqColors.primary : ScoutiqColors.border,
            ),
          ),
          child: done
              ? const Icon(
                  Icons.check_rounded,
                  size: 16,
                  color: ScoutiqColors.onPrimary,
                )
              : Text(
                  '$index',
                  style: ScoutiqText.numeric(
                    size: 15,
                    color: active
                        ? ScoutiqColors.primary
                        : ScoutiqColors.textMuted,
                  ),
                ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: ScoutiqText.label(
            size: 12.5,
            color: on ? ScoutiqColors.textPrimary : ScoutiqColors.textMuted,
          ),
        ),
      ],
    );
  }
}

/// Kesik çizgili video seçme alanı.
class _UploadDropZone extends StatelessWidget {
  const _UploadDropZone({
    required this.ready,
    required this.uploading,
    required this.onTap,
    this.progress,
    this.onCancel,
  });

  final bool ready;
  final bool uploading;
  final double? progress;
  final VoidCallback? onTap;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final accent = ready ? ScoutiqColors.primary : ScoutiqColors.textSecondary;
    final percent = ((progress ?? 0) * 100).round();
    final title = uploading
        ? 'Yükleniyor · %$percent'
        : ready
            ? 'Video hazır'
            : 'Video seç';
    final hint = uploading
        ? (percent >= 100
            ? 'Sunucu videoyu kaydediyor…'
            : 'Bağlantına göre birkaç dakika sürebilir.')
        : ready
            ? 'Değiştirmek için dokun'
            : 'Galeriden seç veya kamerayla çek';

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(ScoutiqRadii.card),
        child: CustomPaint(
          painter: _DashedBorderPainter(
            color: ready
                ? ScoutiqColors.primary.withValues(alpha: 0.6)
                : ScoutiqColors.borderStrong,
            radius: ScoutiqRadii.card,
          ),
          child: Container(
            height: 236,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: ready
                  ? ScoutiqColors.primary.withValues(alpha: 0.06)
                  : ScoutiqColors.surface.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(ScoutiqRadii.card),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: 0.12),
                  ),
                  child: uploading
                      ? Padding(
                          padding: const EdgeInsets.all(14),
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            value: (progress ?? 0) >= 1 ? null : progress,
                            backgroundColor: ScoutiqColors.surfaceHigh,
                          ),
                        )
                      : Icon(
                          ready
                              ? Icons.check_rounded
                              : Icons.cloud_upload_outlined,
                          size: 30,
                          color: accent,
                        ),
                ),
                const SizedBox(height: 16),
                Text(title, style: ScoutiqText.title(size: 17)),
                const SizedBox(height: 4),
                Text(hint, style: ScoutiqText.body(size: 13)),
                if (uploading) ...[
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 40),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 5,
                        backgroundColor: ScoutiqColors.surfaceHigh,
                      ),
                    ),
                  ),
                  if (onCancel != null && (progress ?? 0) < 1)
                    TextButton(
                      onPressed: onCancel,
                      style: TextButton.styleFrom(
                        foregroundColor: ScoutiqColors.textSecondary,
                      ),
                      child: const Text('İptal et'),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.7),
          Radius.circular(radius),
        ),
      );
    const dash = 7.0;
    const gap = 6.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(
          metric.extractPath(distance, distance + dash),
          paint,
        );
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) =>
      old.color != color || old.radius != radius;
}

class _UploadTip extends StatelessWidget {
  const _UploadTip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: ScoutiqColors.textMuted),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: ScoutiqText.body(size: 13.5))),
        ],
      ),
    );
  }
}

/// Geriye dönük import alias.
typedef MultiUploadScreen = HighlightUploadScreen;
