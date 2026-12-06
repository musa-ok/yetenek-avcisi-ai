import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:yetenek_avcisi/core/theme/scoutiq_theme.dart';
import 'package:yetenek_avcisi/services/engagement_api.dart';
import 'package:yetenek_avcisi/widgets/design/scoutiq_ui.dart';

/// Profil kaydedilince artırılır; tamamlama kartları kendini yeniler.
final ValueNotifier<int> profileCompletionVersion = ValueNotifier(0);

const _benefit =
    'Profili %100 olan oyuncular Keşfet\'te “Profili tam” rozetiyle görünür ve '
    'aynı puandaki oyuncuların önünde listelenir.';

Color _ringColor(int percent) {
  if (percent >= 100) return ScoutiqColors.primary;
  if (percent >= 60) return ScoutiqColors.primaryBright;
  if (percent >= 30) return ScoutiqColors.warning;
  return ScoutiqColors.error;
}

/// Ortasında yüzde yazan, dolarken canlanan halka.
class ProfileCompletionRing extends StatelessWidget {
  const ProfileCompletionRing({super.key, required this.percent, this.size = 72});

  final int percent;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = _ringColor(percent);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: percent / 100),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(progress: t, color: color, stroke: size * 0.1),
          child: Center(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${(t * 100).round()}',
                    style: ScoutiqText.numeric(size: size * 0.34, color: ScoutiqColors.textPrimary),
                  ),
                  TextSpan(
                    text: '%',
                    style: ScoutiqText.numeric(size: size * 0.2, color: ScoutiqColors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.color, required this.stroke});

  final double progress;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = ScoutiqColors.surfaceHigh,
    );
    if (progress <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress || old.color != color;
}

/// Sunucudan profil tamamlama durumunu çeker; profil kaydedilince yenilenir.
///
/// [compact] ana sayfa için: yalnızca eksik varsa görünür ve bir sonraki
/// adımı gösterir. Tam hali profil sekmesinde kontrol listesiyle gösterilir.
class ProfileCompletionSection extends StatefulWidget {
  const ProfileCompletionSection({
    super.key,
    required this.onEditProfile,
    required this.onUploadVideo,
    this.compact = false,
    this.padding = EdgeInsets.zero,
  });

  final Future<void> Function() onEditProfile;
  final Future<void> Function() onUploadVideo;
  final bool compact;
  final EdgeInsetsGeometry padding;

  @override
  State<ProfileCompletionSection> createState() => _ProfileCompletionSectionState();
}

class _ProfileCompletionSectionState extends State<ProfileCompletionSection> {
  ProfileCompletion? _data;

  @override
  void initState() {
    super.initState();
    _load();
    profileCompletionVersion.addListener(_load);
  }

  @override
  void dispose() {
    profileCompletionVersion.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await EngagementApi.profileCompletion();
      if (mounted) setState(() => _data = data);
    } catch (_) {
      // Kart olmadan da ekran çalışır.
    }
  }

  Future<void> _act(ProfileCompletionItem? item) async {
    if (item?.key == 'analysis') {
      await widget.onUploadVideo();
    } else {
      await widget.onEditProfile();
    }
    profileCompletionVersion.value++;
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data == null) return const SizedBox.shrink();
    if (widget.compact && data.isComplete) return const SizedBox.shrink();
    return Padding(
      padding: widget.padding,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: widget.compact
            ? ProfileCompletionCard(
                key: ValueKey('c${data.percent}'),
                completion: data,
                onAction: _act,
              )
            : ProfileCompletionChecklist(
                key: ValueKey('f${data.percent}'),
                completion: data,
                onAction: _act,
              ),
      ),
    );
  }
}

/// Ana sayfa kartı: halka + başlık + sıradaki adım + düğme.
class ProfileCompletionCard extends StatelessWidget {
  const ProfileCompletionCard({
    super.key,
    required this.completion,
    required this.onAction,
  });

  final ProfileCompletion completion;
  final Future<void> Function(ProfileCompletionItem? item) onAction;

  @override
  Widget build(BuildContext context) {
    final next = completion.next;
    final isVideo = next?.key == 'analysis';
    return ScoutiqCard(
      radius: 22,
      gradient: ScoutiqGradients.hero,
      borderColor: ScoutiqColors.primary.withValues(alpha: 0.22),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ProfileCompletionRing(percent: completion.percent, size: 68),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Profilin %${completion.percent} tamamlandı',
                      style: ScoutiqText.title(size: 16.5, weight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      completion.headline,
                      style: ScoutiqText.body(size: 13, height: 1.35),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (next != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: ScoutiqColors.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.arrow_circle_right_outlined,
                      size: 20, color: ScoutiqColors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sıradaki: ${next.label}',
                          style: ScoutiqText.label(size: 13.5),
                        ),
                        const SizedBox(height: 2),
                        Text(next.hint, style: ScoutiqText.body(size: 12)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ScoutiqTag(
                    label: '+%${next.points}',
                    color: ScoutiqColors.primary,
                    dense: true,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          ScoutiqPrimaryButton(
            height: 50,
            label: isVideo ? 'Video yükle' : 'Profilini tamamla',
            icon: isVideo ? Icons.add_rounded : Icons.edit_rounded,
            onTap: () => onAction(next),
          ),
        ],
      ),
    );
  }
}

/// Profil sekmesi: tüm alanların listesi, eksikler için kazanılacak yüzde.
class ProfileCompletionChecklist extends StatelessWidget {
  const ProfileCompletionChecklist({
    super.key,
    required this.completion,
    required this.onAction,
  });

  final ProfileCompletion completion;
  final Future<void> Function(ProfileCompletionItem? item) onAction;

  @override
  Widget build(BuildContext context) {
    final done = completion.isComplete;
    final color = _ringColor(completion.percent);
    return ScoutiqCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      done ? 'Profilin tam' : 'Profil doluluğu',
                      style: ScoutiqText.title(size: 16, weight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(completion.headline, style: ScoutiqText.body(size: 12.5)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ProfileCompletionRing(percent: completion.percent, size: 58),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: completion.percent / 100),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, t, _) => LinearProgressIndicator(
                value: t,
                minHeight: 7,
                color: color,
                backgroundColor: ScoutiqColors.surfaceHigh,
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (!done)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                _benefit,
                style: ScoutiqText.body(size: 12, color: ScoutiqColors.textMuted),
              ),
            ),
          for (final item in completion.items)
            _ChecklistRow(item: item, onTap: item.done ? null : () => onAction(item)),
        ],
      ),
    );
  }
}

class _ChecklistRow extends StatelessWidget {
  const _ChecklistRow({required this.item, required this.onTap});

  final ProfileCompletionItem item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 22,
              height: 22,
              margin: const EdgeInsets.only(top: 1),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: item.done ? ScoutiqColors.primary : Colors.transparent,
                border: Border.all(
                  color: item.done ? ScoutiqColors.primary : ScoutiqColors.borderStrong,
                  width: 1.5,
                ),
              ),
              child: item.done
                  ? const Icon(Icons.check_rounded, size: 15, color: ScoutiqColors.onPrimary)
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.label,
                    style: ScoutiqText.label(
                      size: 14,
                      color: item.done ? ScoutiqColors.textSecondary : ScoutiqColors.textPrimary,
                    ),
                  ),
                  if (!item.done) ...[
                    const SizedBox(height: 2),
                    Text(item.hint, style: ScoutiqText.body(size: 12)),
                  ],
                ],
              ),
            ),
            if (!item.done) ...[
              const SizedBox(width: 8),
              Text(
                '+%${item.points}',
                style: ScoutiqText.numeric(size: 16, color: ScoutiqColors.primary),
              ),
              const Icon(Icons.chevron_right_rounded, color: ScoutiqColors.textMuted, size: 20),
            ],
          ],
        ),
      ),
    );
  }
}
