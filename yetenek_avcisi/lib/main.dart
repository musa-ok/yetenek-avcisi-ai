import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'dart:ui' as ui;
import 'dart:io';
import 'dart:convert';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'package:yetenek_avcisi/app_services.dart';
import 'package:yetenek_avcisi/app_theme.dart';
import 'package:yetenek_avcisi/screens/highlight_upload_screen.dart';
import 'package:yetenek_avcisi/core/theme/scoutiq_theme.dart';
import 'package:yetenek_avcisi/widgets/design/scoutiq_ui.dart';
import 'package:yetenek_avcisi/screens/contact/contact_flow.dart';
import 'package:yetenek_avcisi/demo/demo_backend.dart';
import 'package:http/http.dart' as http;
import 'package:yetenek_avcisi/screens/onboarding/onboarding_screen.dart';
import 'package:yetenek_avcisi/widgets/design/moments_list.dart';
import 'package:yetenek_avcisi/widgets/design/profile_completion_card.dart';
import 'package:yetenek_avcisi/screens/explore/leaderboard_screen.dart';
import 'package:yetenek_avcisi/screens/explore/saved_searches_screen.dart';
import 'package:yetenek_avcisi/services/engagement_api.dart';
import 'package:flutter/services.dart';
import 'package:yetenek_avcisi/widgets/explore/explore_player_card.dart';
import 'package:yetenek_avcisi/screens/player_stats_screen.dart';
import 'package:yetenek_avcisi/screens/fullscreen_multi_video_player.dart';
import 'package:yetenek_avcisi/screens/video_player_screen.dart';
import 'package:yetenek_avcisi/screens/complete_profile_screen.dart'
    hide kPitchGreen, kElevatedCard, kScaffoldDark;
import 'package:yetenek_avcisi/screens/otp_verification_screen.dart'
    hide kPitchGreen, kElevatedCard, kScaffoldDark;
import 'package:yetenek_avcisi/services/multi_upload_service.dart';
import 'package:yetenek_avcisi/widgets/analysis_finalize_dialog.dart';
import 'package:yetenek_avcisi/widgets/smart_summary_card.dart';
import 'package:yetenek_avcisi/widgets/slot_breakdown_card.dart';
import 'package:yetenek_avcisi/widgets/combined_ovr_strip.dart';
import 'package:yetenek_avcisi/widgets/scoutiq_logo_mark.dart';
import 'package:yetenek_avcisi/core/app_notifiers.dart';
import 'package:yetenek_avcisi/widgets/home_merged_stats_section.dart';
import 'package:yetenek_avcisi/widgets/home_merged_stats_labels.dart';
import 'package:yetenek_avcisi/widgets/home_loading_skeleton.dart';
import 'package:yetenek_avcisi/core/auth/session_auth.dart';
import 'package:yetenek_avcisi/core/deep_link/deep_link_service.dart';
import 'package:yetenek_avcisi/core/utils/fifa_six_stats.dart';
import 'package:yetenek_avcisi/core/utils/position_display.dart';
import 'package:yetenek_avcisi/core/settings/app_settings.dart';
import 'package:yetenek_avcisi/core/utils/share_helper.dart';
import 'package:yetenek_avcisi/core/utils/fifa_share_image.dart';
import 'dart:async';
import 'dart:typed_data';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:yetenek_avcisi/screens/privacy_policy_screen.dart'
    hide kElevatedCard, kScaffoldDark;
import 'package:yetenek_avcisi/screens/forgot_password_screen.dart';
import 'package:yetenek_avcisi/screens/pending_approval_screen.dart';
import 'package:yetenek_avcisi/screens/admin_panel_screen.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:yetenek_avcisi/core/constants/app_constants.dart';
import 'package:yetenek_avcisi/core/api/api_client.dart';
import 'package:yetenek_avcisi/core/constants/turkish_cities.dart';
import 'package:yetenek_avcisi/core/utils/social_auth_helper.dart';
import 'package:yetenek_avcisi/features/product/player_compare_screen.dart';
import 'package:yetenek_avcisi/features/product/player_profile_edit_sheet.dart';
import 'package:yetenek_avcisi/features/product/product_screens.dart';
import 'package:yetenek_avcisi/core/navigation/app_navigator.dart';
import 'package:yetenek_avcisi/services/push_notification_service.dart';

part 'app/l10n.dart';
part 'screens/auth/auth_screens.dart';
part 'screens/home/home_screens.dart';
part 'screens/explore/explore_screen.dart';
part 'screens/profile/profile_screens.dart';
part 'screens/home/player_cards.dart';
part 'screens/profile/my_content_screens.dart';
part 'screens/player/player_detail_screen.dart';
part 'screens/profile/edit_profile_screen.dart';

void main() {
  if (kDemoMode) {
    // Demo sürümü: bütün HTTP istekleri gömülü örnek veriyle yanıtlanır.
    // Flutter çizim ve dokunma olaylarını, başlatıldığı zone içinde çalıştırır;
    // bu yüzden uygulamanın tamamı demo istemcisinin zone'unda başlatılır.
    http.runWithClient(_startApp, DemoBackend.client);
    return;
  }
  _startApp();
}

/// Gömülü Google yazı tiplerinin (OFL) lisansları, Lisanslar sayfasında görünsün.
void _registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final (slug, family) in const [
      ('inter', 'Inter'),
      ('plusjakartasans', 'Plus Jakarta Sans'),
      ('barlowcondensed', 'Barlow Condensed'),
    ]) {
      final text = await rootBundle.loadString('assets/google_fonts/OFL-$slug.txt');
      yield LicenseEntryWithLineBreaks(['google_fonts', family], text);
    }
  });
}

Future<void> _startApp() async {
  WidgetsFlutterBinding.ensureInitialized();
  ErrorWidget.builder = (details) => Material(
    color: const Color(0xFF06090E),
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          details.exceptionAsString(),
          style: const TextStyle(color: Colors.white70, fontSize: 13),
          textAlign: TextAlign.center,
        ),
      ),
    ),
  );
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('[FlutterError] ${details.exceptionAsString()}');
  };
  _registerFontLicenses();
  if (kDemoMode) {
    // Yazı tipleri uygulamaya gömülü; demo hiçbir yere bağlanmasın.
    GoogleFonts.config.allowRuntimeFetching = false;
    await DemoBackend.load();
  }
  runApp(const ScoutiqApp());
  unawaited(_bootstrapAppServices());
}

Future<void> _bootstrapAppServices() async {
  await _loadSavedLanguage();
  try {
    await PushNotificationService.initialize();
  } catch (e, st) {
    debugPrint('[FCM] main init hatasi: $e\n$st');
  }
  await SessionStore.restoreIntoNotifier();
  try {
    await SessionAuth.warmSessionAfterRestore();
  } catch (e, st) {
    debugPrint('[Auth] session warm: $e\n$st');
  }
  try {
    await PushNotificationService.applyNotificationPreference();
  } catch (e, st) {
    debugPrint('[FCM] preference sync: $e\n$st');
  }
  try {
    await DeepLinkService.init();
  } catch (e, st) {
    debugPrint('[DeepLink] init: $e\n$st');
  }
  currentAccessTokenNotifier.addListener(() {
    PushNotificationService.applyNotificationPreference();
  });
}

class ScoutiqApp extends StatefulWidget {
  const ScoutiqApp({super.key});

  @override
  State<ScoutiqApp> createState() => _ScoutiqAppState();
}

class _ScoutiqAppState extends State<ScoutiqApp> with WidgetsBindingObserver {
  StreamSubscription<DeepLinkTarget>? _deepLinkSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _deepLinkSub = DeepLinkService.stream.listen(_onDeepLink);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(SessionAuth.warmSessionAfterRestore());
    }
  }

  void _onDeepLink(DeepLinkTarget target) {
    final nav = appNavigatorKey.currentState;
    if (nav == null) return;
    switch (target) {
      case DeepLinkPlayer(:final playerId):
        BackendApi.fetchPlayerDetail(playerId)
            .then((detail) {
              if (!nav.mounted) return;
              nav.push(
                MaterialPageRoute(
                  builder: (_) => PlayerDetailScreen(player: detail.player),
                ),
              );
            })
            .catchError((e) => debugPrint('[DeepLink] player: $e'));
      case DeepLinkInvite():
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _deepLinkSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appLanguageNotifier,
      builder: (context, _) {
        final l10n = L10n(appLanguageNotifier.value);
        return MaterialApp(
          navigatorKey: appNavigatorKey,
          title: l10n.appTitle,
          debugShowCheckedModeBanner: false,
          theme: ScoutiqTheme.dark,
          builder: (context, child) =>
              L10nScope(l10n: l10n, child: child ?? const SplashScreen()),
          home: const SplashScreen(),
        );
      },
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnim;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );

    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.6, curve: Curves.easeIn),
      ),
    );
    _scaleAnim = Tween<double>(begin: 0.7, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.7, curve: Curves.easeOutBack),
      ),
    );

    _controller.forward();

    unawaited(loadOnboardingSeen());
    Future.delayed(const Duration(milliseconds: 2600), () async {
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const SessionRouter(),
          transitionsBuilder: (_, anim, __, child) =>
              FadeTransition(opacity: anim, child: child),
          transitionDuration: const Duration(milliseconds: 500),
        ),
      );
      await PushNotificationService.handlePendingLaunchNotification();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ScoutiqColors.background,
      body: ScoutiqBackdrop(
        intensity: 1.25,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  return Opacity(
                    opacity: _fadeAnim.value,
                    child: Transform.scale(
                      scale: _scaleAnim.value,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(28),
                              boxShadow: ScoutiqShadows.glow(),
                            ),
                            child: const ScoutiqLogoMark(size: 108),
                          ),
                          const SizedBox(height: 28),
                          Text(
                            AppConstants.appName,
                            style: ScoutiqText.display(size: 36),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            AppConstants.appTagline,
                            style: ScoutiqText.body(size: 14.5),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 64,
              child: Center(
                child: SizedBox(
                  width: 96,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: const LinearProgressIndicator(minHeight: 3),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SessionRouter extends StatelessWidget {
  const SessionRouter({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([currentUserNotifier, onboardingSeenNotifier]),
      builder: (context, _) {
        final user = currentUserNotifier.value;
        if (user == null) {
          return onboardingSeenNotifier.value == false
              ? const OnboardingScreen()
              : const LoginScreen();
        }

        // Doğrulanmamış kullanıcı → OTP ekranına yönlendir
        if (!user.isVerified) {
          return OtpVerificationScreen(
            email: user.email ?? '',
            isSocialLogin: false,
            autoResendOnLoad: false,
          );
        }

        final role = (user.role ?? '').toLowerCase().trim();

        // Admin -> Admin Panel
        if (role == 'admin') {
          return const AdminPanelScreen();
        }

        // Pending Scout -> Pending Approval Screen
        if (role == 'pending_scout') {
          return const PendingApprovalScreen();
        }

        // Approved Scout or any other role -> Main Screen
        return const MainScreen();
      },
    );
  }

  void _refreshUserData() async {
    // Refresh session from storage to get updated user data
    try {
      await SessionStore.restoreIntoNotifier();
    } catch (e) {
      debugPrint('Session refresh error: $e');
    }
  }
}
