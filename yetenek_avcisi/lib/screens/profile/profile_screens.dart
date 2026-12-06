part of 'package:yetenek_avcisi/main.dart';

String _kvkkExportErrorMessage(Object e) {
  if (e is ApiException) return e.message;
  final raw = e.toString();
  if (raw.contains('sharePositionOrigin')) {
    return 'Paylaşım penceresi açılamadı. Lütfen tekrar deneyin.';
  }
  if (raw.contains('Not Found') || raw.contains('404')) {
    return 'Veri export bu sunucuda henüz yok. Yerel backend veya güncel API kullanın.';
  }
  return 'Veri indirilemedi. Lütfen tekrar deneyin.';
}

Future<void> _profileHandleLogout(BuildContext context) async {
  final l = L10nScope.of(context);
  final bool? shouldLogout = await showCupertinoDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return CupertinoAlertDialog(
        title: Text(l.logoutTitle),
        content: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(l.logoutMessage),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l.cancel),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l.confirm),
          ),
        ],
      );
    },
  );

  if (shouldLogout == true && context.mounted) {
    await SessionStore.clear();
    appNavigatorKey.currentState?.popUntil((route) => route.isFirst);
  }
}

void _profileShowDeleteAccountDialog(BuildContext context) {
  final l = L10nScope.of(context);
  showCupertinoDialog(
    context: context,
    builder: (dialogContext) => CupertinoAlertDialog(
      title: Text(l.en ? 'Delete Account?' : 'Hesabı Sil?'),
      content: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          l.en
              ? 'Your account and all data will be permanently deleted. This cannot be undone.'
              : 'Hesabınız ve tüm verileriniz kalıcı olarak silinecek. Bu işlem geri alınamaz.',
        ),
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(l.cancel),
        ),
        CupertinoDialogAction(
          isDestructiveAction: true,
          onPressed: () async {
            Navigator.pop(dialogContext);

            bool deleted = false;
            String errorMsg = '';

            try {
              await BackendApi.deleteMyAccount();
              deleted = true;
            } catch (e) {
              errorMsg = '$e';
            }

            if (context.mounted) {
              if (deleted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('✅ Hesabınız ve tüm verileriniz silindi'),
                    backgroundColor: ScoutiqColors.successContainer,
                  ),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('❌ Hesap silinemedi: $errorMsg'),
                    backgroundColor: ScoutiqColors.errorContainer,
                    duration: const Duration(seconds: 5),
                  ),
                );
              }

              appNavigatorKey.currentState?.pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            }
          },
          child: Text(l.en ? 'Delete Account' : 'Hesabı Sil'),
        ),
      ],
    ),
  );
}

Future<void> _profileExportKvkkData(BuildContext context) async {
  final shareOrigin = ShareHelper.originFor(context);
  try {
    final data = await BackendApi.exportMyData();
    final dir = await getTemporaryDirectory();
    final f = File(
      '${dir.path}/scoutiq_export_${DateTime.now().millisecondsSinceEpoch}.json',
    );
    await f.writeAsString(const JsonEncoder.withIndent('  ').convert(data));
    if (!context.mounted) return;
    await ShareHelper.shareXFiles(
      [XFile(f.path, mimeType: 'application/json')],
      context: context,
      text: 'Yetenek Avcısı veri dışa aktarımı',
      sharePositionOrigin: shareOrigin,
    );
  } catch (e) {
    if (context.mounted) {
      final msg = _kvkkExportErrorMessage(e);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            msg,
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor: const Color(0xFF212C3F),
        ),
      );
    }
  }
}

class ClubProfileScreen extends StatelessWidget {
  const ClubProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const horizontal = ScoutiqSpace.page;
    final l = L10nScope.of(context);

    return ListenableBuilder(
      listenable: currentUserNotifier,
      builder: (context, _) {
        final user = currentUserNotifier.value;
        if (user == null) return const SessionRouter();
        final isScout = user.role == 'Scout';
        final phone = user.phoneNumber?.trim() ?? '';

        return SafeArea(
          bottom: false,
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              horizontal,
              10,
              horizontal,
              MediaQuery.paddingOf(context).bottom + 24,
            ),
            children: [
              ScoutiqPageTitle(
                title: l.tabProfile,
                actions: [
                  ScoutiqIconButton(
                    icon: Icons.settings_outlined,
                    tooltip: l.settings,
                    onTap: () => _openSettings(context),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              ScoutiqCard(
                onTap: () => _openEditProfile(context),
                gradient: ScoutiqGradients.hero,
                borderColor: ScoutiqColors.primary.withValues(alpha: 0.18),
                radius: 24,
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    ScoutiqAvatar(
                      name: user.fullName,
                      imageUrl: user.profileImageUrl,
                      size: 68,
                      ring: true,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.fullName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: ScoutiqText.title(
                              size: 20,
                              weight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            user.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ScoutiqText.body(size: 13),
                          ),
                          if (phone.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(phone, style: ScoutiqText.body(size: 13)),
                          ],
                          const SizedBox(height: 10),
                          ScoutiqTag(
                            label: l.profileSubtitleForRole(user.role),
                            icon: isScout
                                ? Icons.verified_outlined
                                : Icons.sports_soccer_rounded,
                            color: ScoutiqColors.primary,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.edit_outlined,
                      color: ScoutiqColors.textSecondary,
                      size: 20,
                    ),
                  ],
                ),
              ),
              if (!isScout)
                ProfileCompletionSection(
                  padding: const EdgeInsets.only(top: 14),
                  onEditProfile: () => _openEditProfile(context),
                  onUploadVideo: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MultiUploadScreen(key: UniqueKey(), forceNew: true),
                    ),
                  ),
                ),
              const SizedBox(height: 26),
              _ProfileGroupLabel(l.en ? 'Activity' : 'Aktivite'),
              _ProfileMenuGroup(
                items: [
                  if (isScout) ...[
                    _ProfileMenuItem(
                      icon: Icons.history_rounded,
                      title: l.analysisHistory,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const AnalysisHistoryScreen(),
                        ),
                      ),
                    ),
                    _ProfileMenuItem(
                      icon: Icons.visibility_outlined,
                      title: l.en ? 'My Watchlist' : 'İzleme Listem',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const WatchlistScreen(),
                        ),
                      ),
                    ),
                    _ProfileMenuItem(
                      icon: Icons.mark_email_unread_outlined,
                      title: 'İletişim isteklerim',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ContactRequestsScreen(incoming: false),
                        ),
                      ),
                    ),
                    _ProfileMenuItem(
                      icon: Icons.notifications_active_outlined,
                      title: 'Kayıtlı aramalar',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SavedSearchesScreen(),
                        ),
                      ),
                    ),
                  ] else ...[
                    _ProfileMenuItem(
                      icon: Icons.mark_email_unread_outlined,
                      title: 'İletişim istekleri',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ContactRequestsScreen(incoming: true),
                        ),
                      ),
                    ),
                    _ProfileMenuItem(
                      icon: Icons.insights_rounded,
                      title: l.myStatistics,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const MyStatisticsScreen(),
                        ),
                      ),
                    ),
                    _ProfileMenuItem(
                      icon: Icons.video_library_outlined,
                      title: l.en ? 'My Videos' : 'Yüklediğim Videolar',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const MyVideosScreen(),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 22),
              _ProfileGroupLabel(l.en ? 'Account' : 'Hesap'),
              _ProfileMenuGroup(
                items: [
                  _ProfileMenuItem(
                    icon: Icons.notifications_none_rounded,
                    title: l.notifications,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const NotificationsScreen(),
                      ),
                    ),
                  ),
                  _ProfileMenuItem(
                    icon: Icons.settings_outlined,
                    title: l.settings,
                    onTap: () => _openSettings(context),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openSettings(BuildContext context) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const LocalSettingsScreen()),
    );
  }

  Future<void> _openEditProfile(BuildContext context) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const EditProfileScreen()),
    );
    profileCompletionVersion.value++;
  }

}

class LocalSettingsScreen extends StatefulWidget {
  const LocalSettingsScreen({super.key});

  @override
  State<LocalSettingsScreen> createState() => _LocalSettingsScreenState();
}

class _LocalSettingsScreenState extends State<LocalSettingsScreen> {
  bool _notificationsEnabled = true;
  bool _mobileUploadAllowed = false;
  bool _loading = true;
  bool _saving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final pushOn = await PushNotificationService.refreshPushPreferenceForSettings();
      if (!mounted) return;

      setState(() {
        _notificationsEnabled = pushOn;
        _mobileUploadAllowed =
            prefs.getBool(AppSettings.mobileUploadKey) ?? false;
        _loading = false;
        _loadError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = L10n(appLanguageNotifier.value).settingsLoadFailed;
      });
    }
  }

  void _showSettingsSnack(String message, {bool isError = false}) {
    if (!mounted || message.trim().isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(color: Colors.white, fontSize: 14),
        ),
        backgroundColor: isError ? ScoutiqColors.error : const Color(0xFF212C3F),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _onNotificationsChanged(bool value) async {
    final l = L10n(appLanguageNotifier.value);
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await PushNotificationService.setNotificationsEnabled(value);
      final actual = await PushNotificationService.loadEffectivePushEnabled();
      if (!mounted) return;
      setState(() => _notificationsEnabled = actual);
      _showSettingsSnack(
        actual ? l.notificationsEnabledSnack : l.notificationsDisabledSnack,
      );
    } catch (e) {
      if (!mounted) return;
      final actual = await PushNotificationService.loadEffectivePushEnabled();
      setState(() => _notificationsEnabled = actual);
      _showSettingsSnack(
        e is StateError
            ? e.message
            : '${l.settingsLoadFailed} ${e is StateError ? e.message : ''}'.trim(),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _onMobileUploadChanged(bool value) async {
    final l = L10n(appLanguageNotifier.value);
    setState(() => _mobileUploadAllowed = value);
    try {
      await AppSettings.setMobileUploadAllowed(value);
      if (!mounted) return;
      _showSettingsSnack(
        value ? l.mobileUploadEnabledSnack : l.mobileUploadDisabledSnack,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _mobileUploadAllowed = !value);
      _showSettingsSnack(l.settingsLoadFailed, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10nScope.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          l.settings,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: kPitchGreen))
          : _loadError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, color: ScoutiqColors.error),
                    const SizedBox(height: 10),
                    Text(
                      _loadError!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () {
                        setState(() {
                          _loading = true;
                          _loadError = null;
                        });
                        _loadSettings();
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: kPitchGreen,
                        side: const BorderSide(color: kPitchGreen),
                      ),
                      child: Text(l.tryAgain),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
              children: [
                _SettingsCard(
                  title: l.notifications,
                  subtitle: l.notificationsSub,
                  trailing: Switch.adaptive(
                    value: _notificationsEnabled,
                    activeThumbColor: kPitchGreen,
                    activeTrackColor: kPitchGreen.withValues(alpha: 0.45),
                    onChanged: _saving ? null : _onNotificationsChanged,
                  ),
                ),
                const SizedBox(height: 10),
                _SettingsCard(
                  title: l.mobileDataUpload,
                  subtitle: l.mobileDataUploadSub,
                  trailing: Switch.adaptive(
                    value: _mobileUploadAllowed,
                    activeThumbColor: kPitchGreen,
                    activeTrackColor: kPitchGreen.withValues(alpha: 0.45),
                    onChanged: _onMobileUploadChanged,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  l.en ? 'Account' : 'Hesap',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.55),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                _ProfileMenuGroup(
                  items: [
                    _ProfileMenuItem(
                      icon: Icons.download_rounded,
                      title: l.en
                          ? 'Export My Data (KVKK)'
                          : 'Verilerimi İndir (KVKK)',
                      onTap: () => _profileExportKvkkData(context),
                    ),
                    if ((currentUserNotifier.value?.role ?? '')
                        .toLowerCase() ==
                        'scout')
                      _ProfileMenuItem(
                        icon: Icons.link_rounded,
                        title: l.en ? 'Invite Scouts' : 'Scout Davet Linki',
                        onTap: () async {
                          try {
                            final ref = await BackendApi.fetchReferralLink();
                            final code =
                                '${ref['referral_code'] ?? ''}'.trim();
                            final text =
                                '${ref['share_text'] ?? ref['https_link']}';
                            if (!context.mounted) return;
                            if (code.isNotEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                AppSnackBars.success(
                                  'Davet kodunuz: $code',
                                  duration: const Duration(seconds: 4),
                                ),
                              );
                            }
                            await ShareHelper.shareText(
                              text,
                              context: context,
                            );
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Davet linki alınamadı: $e'),
                                ),
                              );
                            }
                          }
                        },
                      ),
                    _ProfileMenuItem(
                      icon: Icons.logout_rounded,
                      title: l.logout,
                      isDanger: true,
                      onTap: () => _profileHandleLogout(context),
                    ),
                    _ProfileMenuItem(
                      icon: Icons.delete_forever_rounded,
                      title: l.en ? 'Delete Account' : 'Hesabımı Sil',
                      isDanger: true,
                      onTap: () => _profileShowDeleteAccountDialog(context),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({
    required this.title,
    required this.subtitle,
    required this.trailing,
  });

  final String title;
  final String subtitle;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return ScoutiqCard(
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: ScoutiqText.title(size: 15)),
                const SizedBox(height: 4),
                Text(subtitle, style: ScoutiqText.body(size: 13)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          trailing,
        ],
      ),
    );
  }
}

class _ProfileGroupLabel extends StatelessWidget {
  const _ProfileGroupLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
      child: Text(
        label,
        style: ScoutiqText.label(
          size: 13,
          color: ScoutiqColors.textMuted,
          weight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ProfileMenuItem {
  const _ProfileMenuItem({
    required this.icon,
    required this.title,
    required this.onTap,
    this.isDanger = false,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool isDanger;
}

/// Profil / ayarlar: tek kart içinde bölünmüş menü satırları.
class _ProfileMenuGroup extends StatelessWidget {
  const _ProfileMenuGroup({required this.items});

  final List<_ProfileMenuItem> items;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: ScoutiqColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: ScoutiqColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 64),
            _ProfileMenuRow(item: items[i]),
          ],
        ],
      ),
    );
  }
}

class _ProfileMenuRow extends StatelessWidget {
  const _ProfileMenuRow({required this.item});

  final _ProfileMenuItem item;

  @override
  Widget build(BuildContext context) {
    final accent =
        item.isDanger ? ScoutiqColors.error : ScoutiqColors.textPrimary;

    return InkWell(
      onTap: item.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: item.isDanger
                    ? ScoutiqColors.error.withValues(alpha: 0.12)
                    : ScoutiqColors.surfaceLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(item.icon, color: accent, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                item.title,
                style: ScoutiqText.label(size: 15, color: accent),
              ),
            ),
            if (!item.isDanger)
              const Icon(
                Icons.chevron_right_rounded,
                color: ScoutiqColors.textMuted,
                size: 22,
              ),
          ],
        ),
      ),
    );
  }
}
