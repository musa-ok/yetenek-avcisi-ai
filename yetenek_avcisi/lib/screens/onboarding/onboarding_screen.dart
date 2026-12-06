import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yetenek_avcisi/core/constants/app_constants.dart';
import 'package:yetenek_avcisi/core/theme/scoutiq_theme.dart';
import 'package:yetenek_avcisi/widgets/design/scoutiq_ui.dart';
import 'package:yetenek_avcisi/widgets/scoutiq_logo_mark.dart';

const _seenKey = 'onboarding_seen_v1';

/// İlk açılışta tanıtım gösterilip gösterilmeyeceği (null: henüz okunmadı).
final ValueNotifier<bool?> onboardingSeenNotifier = ValueNotifier(null);

Future<void> loadOnboardingSeen() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    onboardingSeenNotifier.value = prefs.getBool(_seenKey) ?? false;
  } catch (_) {
    onboardingSeenNotifier.value = true; // tercih okunamazsa tanıtımı atla
  }
}

Future<void> markOnboardingSeen() async {
  onboardingSeenNotifier.value = true;
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_seenKey, true);
  } catch (_) {}
}

/// 3 adımlı tanıtım: videonu yükle → puanını al → scout'lar görsün.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  int _index = 0;

  static const _steps = [
    (
      title: 'Maç özetini yükle',
      body: '3–4 dakikalık bir video yeterli. Telefonundan seç, gerisini biz hallederiz.',
    ),
    (
      title: 'Yapay zekâ puanlasın',
      body: 'Hız, şut, pas, dripling, savunma ve fizik: videoda gördüğü her şeyi puanlar, sana en uygun mevkiyi önerir.',
    ),
    (
      title: 'Scout\'lar seni keşfetsin',
      body: 'Profilin Keşfet\'te yer alır. Bir scout seninle iletişime geçmek isterse önce senin onayın gerekir.',
    ),
  ];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() {
    HapticFeedback.selectionClick();
    if (_index < _steps.length - 1) {
      _pages.nextPage(
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    } else {
      markOnboardingSeen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = _index == _steps.length - 1;
    return Scaffold(
      body: ScoutiqBackdrop(
        intensity: 1.15,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
                child: Row(
                  children: [
                    const ScoutiqLogoMark(size: 34),
                    const SizedBox(width: 10),
                    Text(AppConstants.appName, style: ScoutiqText.title(size: 18, weight: FontWeight.w800)),
                    const Spacer(),
                    TextButton(
                      onPressed: markOnboardingSeen,
                      style: TextButton.styleFrom(foregroundColor: ScoutiqColors.textSecondary),
                      child: const Text('Atla'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  itemCount: _steps.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (context, i) => _OnboardingPage(
                    index: i,
                    title: _steps[i].title,
                    body: _steps[i].body,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < _steps.length; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: i == _index ? 26 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: i == _index
                                  ? ScoutiqColors.primary
                                  : ScoutiqColors.surfaceHigh,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    ScoutiqPrimaryButton(
                      label: last ? 'Başlayalım' : 'Devam',
                      icon: last ? Icons.arrow_forward_rounded : null,
                      onTap: _next,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({
    required this.index,
    required this.title,
    required this.body,
  });

  final int index;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(height: 280, child: Center(child: _illustration(index))),
          const SizedBox(height: 36),
          Text(
            title,
            textAlign: TextAlign.center,
            style: ScoutiqText.display(size: 30),
          ),
          const SizedBox(height: 12),
          Text(
            body,
            textAlign: TextAlign.center,
            style: ScoutiqText.body(size: 15.5, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _illustration(int i) {
    switch (i) {
      case 0:
        return const _UploadIllustration();
      case 1:
        return const _RadarIllustration();
      default:
        return const _ScoutIllustration();
    }
  }
}

class _UploadIllustration extends StatelessWidget {
  const _UploadIllustration();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 190,
          height: 240,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: ScoutiqGradients.card,
            border: Border.all(color: ScoutiqColors.borderStrong),
            boxShadow: ScoutiqShadows.card,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 74,
                height: 74,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: ScoutiqGradients.primary,
                  boxShadow: ScoutiqShadows.glow(),
                ),
                child: const Icon(Icons.play_arrow_rounded,
                    size: 42, color: ScoutiqColors.onPrimary),
              ),
              const SizedBox(height: 22),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 26),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: const LinearProgressIndicator(value: 0.72, minHeight: 6),
                ),
              ),
              const SizedBox(height: 10),
              Text('%72', style: ScoutiqText.numeric(size: 18, color: ScoutiqColors.textSecondary)),
            ],
          ),
        ),
        Positioned(
          right: 30,
          top: 16,
          child: _Floating(icon: Icons.cloud_upload_outlined, color: ScoutiqColors.sky),
        ),
      ],
    );
  }
}

class _RadarIllustration extends StatelessWidget {
  const _RadarIllustration();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        const StatRadar(
          size: 250,
          stats: [
            (label: 'HIZ', value: 88),
            (label: 'ŞUT', value: 81),
            (label: 'PAS', value: 72),
            (label: 'DRİ', value: 84),
            (label: 'SAV', value: 52),
            (label: 'FİZ', value: 70),
          ],
        ),
        Positioned(
          bottom: 4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: ScoutiqColors.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: ScoutiqColors.primary.withValues(alpha: 0.4)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('78', style: ScoutiqText.numeric(size: 24, color: ScoutiqColors.primary)),
                const SizedBox(width: 8),
                Text('Forvet uyumlu', style: ScoutiqText.label(size: 13)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ScoutIllustration extends StatelessWidget {
  const _ScoutIllustration();

  @override
  Widget build(BuildContext context) {
    Widget row(String name, int ovr, double opacity) => Opacity(
          opacity: opacity,
          child: Container(
            width: 250,
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              gradient: ScoutiqGradients.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: ScoutiqColors.border),
            ),
            child: Row(
              children: [
                ScoutiqAvatar(name: name, size: 36),
                const SizedBox(width: 10),
                Expanded(child: Text(name, style: ScoutiqText.title(size: 14))),
                OvrBadge(ovr: ovr, size: 36),
              ],
            ),
          ),
        );
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            row('Deniz Kaya', 84, 0.55),
            row('Sen', 82, 1),
            row('Ege Aydın', 79, 0.55),
          ],
        ),
        Positioned(
          right: -6,
          top: 62,
          child: _Floating(icon: Icons.visibility_outlined, color: ScoutiqColors.primary),
        ),
        Positioned(
          left: -4,
          bottom: 30,
          child: _Floating(icon: Icons.verified_user_outlined, color: ScoutiqColors.gold),
        ),
      ],
    );
  }
}

class _Floating extends StatelessWidget {
  const _Floating({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: ScoutiqColors.surfaceLight,
        border: Border.all(color: color.withValues(alpha: 0.5)),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.25), blurRadius: 18)],
      ),
      child: Icon(icon, color: color, size: 22),
    );
  }
}
