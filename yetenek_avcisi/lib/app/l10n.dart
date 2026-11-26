part of 'package:yetenek_avcisi/main.dart';

enum AppLanguage { tr, en }

final ValueNotifier<AppLanguage> appLanguageNotifier = ValueNotifier(
  AppLanguage.tr,
);
/// Uygulama yalnızca Türkçe. Eski sürümlerde kaydedilmiş dil tercihi
/// (çevirisi yarım kalmış İngilizce) yok sayılır.
Future<void> _loadSavedLanguage() async {
  appLanguageNotifier.value = AppLanguage.tr;
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('settings_language');
  } catch (_) {}
}

class L10n {
  const L10n(this.lang);
  final AppLanguage lang;
  bool get en => lang == AppLanguage.en;

  String get appTitle => AppConstants.appName;

  String get loginSubtitle => en
      ? 'Sign in as a player or scout — manage your profile and discover talent.'
      : 'Futbolcu veya scout hesabınla giriş yap; profilini yönet, yetenekleri keşfet.';

  String get password => en ? 'Password' : 'Şifre';

  String get forgotPassword => en ? 'Forgot password?' : 'Şifremi Unuttum?';

  String get login => en ? 'Sign In' : 'Giriş Yap';

  String get noAccount => en ? 'No account? ' : 'Hesabın yok mu? ';

  String get register => en ? 'Sign Up' : 'Kayıt Ol';

  String registerTitle2(String role) => en
      ? (role == 'Scout' ? 'Create Scout Account' : 'Create Player Account')
      : (role == 'Scout' ? 'Yeni Scout Hesabı' : 'Yeni Futbolcu Hesabı');
  String get registerTitle => en ? 'Create account' : 'Yeni Scout Hesabı';

  String get registerSubtitle => en
      ? 'Choose scout or player and start with the right experience.'
      : 'Scout veya futbolcu profili oluştur, doğru deneyimle başla.';

  String get fullName => en ? 'Full name' : 'Tam Adınız';

  String get scout => 'Scout';
  String get player => en ? 'Player' : 'Futbolcu';

  String get confirmPassword => en ? 'Confirm password' : 'Şifre Tekrar';

  String get signUp => en ? 'Sign Up' : 'Kayıt Ol';

  String get haveAccount =>
      en ? 'Already have an account? ' : 'Zaten hesabın var mı? ';

  String get fallbackName => en ? 'User' : 'Kullanıcı';

  String get tabHome => en ? 'Home' : 'Ana Sayfa';

  String get tabDiscover => en ? 'Explore' : 'Keşfet';

  String get tabProfile => en ? 'Profile' : 'Profil';

  String get fabRecord => en ? 'Record player' : 'Oyuncu Çek';

  String welcomeBack(String name) =>
      en ? 'Welcome back, $name' : 'Hoş Geldin, $name';

  String accountType(String roleRaw) {
    final label = roleRaw == 'Futbolcu'
        ? (en ? 'Player' : 'Futbolcu')
        : (en ? 'Scout' : 'Scout');
    return en ? 'Account: $label' : 'Hesap Türü: $label';
  }

  String get prospectsTitle => en ? 'Young talent' : 'Genç Yetenekler';

  String get topProspects => en ? 'Top prospects' : 'Top Prospects';

  String get sectionMyStats => en ? 'My stats' : 'Benim İstatistiklerim';

  String get sectionScoutReports =>
      en ? 'Recent scout reports' : 'Recent Scout Reports';

  String get ratingOverall => en ? 'Overall rating' : 'Genel Reyting';

  String get statPace => en ? 'Pace' : 'Hız';

  String get statFinishing => en ? 'Finishing' : 'Bitiricilik';

  String get statShooting => en ? 'Shooting' : 'Şut';

  String get statPassing => en ? 'Passing' : 'Pas';

  String get statDribbling => en ? 'Dribbling' : 'Dripling';

  String get statDefending => en ? 'Defending' : 'Savunma';

  String get statPhysical => en ? 'Physical' : 'Fizik';

  String get fabStartAnalysis => en ? 'Start analysis' : 'Analize Başla';

  String get fabImproveScore =>
      en ? 'Boost your score (upload new video)' : 'Puanını Yükselt (Yeni Video Yükle)';

  String get shareStats => en ? 'Share stats' : 'İstatistikleri paylaş';

  String get shareFailed => en ? 'Share failed' : 'Paylaşım başarısız';

  String get myStatsEmptyHint => en
      ? 'Complete a video analysis to see your stats here.'
      : 'İstatistiklerin analiz tamamlanınca burada görünür.';

  String yearsOld(int age) => en ? '$age yrs' : '$age yaş';

  String positionLine(String position) =>
      en ? 'Position: $position' : 'Pozisyon: $position';

  String positionCompatLabel(String position) =>
      en ? 'Fits $position' : '$position uyumlu';

  String get searchHint => en ? 'Search players...' : 'Oyuncu ara...';

  String posChip(String raw) {
    switch (raw) {
      case 'Tum':
        return en ? 'All' : 'Tüm';
      case 'Forvet':
        return en ? 'FW' : 'Forvet';
      case 'Orta Saha':
        return en ? 'MID' : 'Orta Saha';
      case 'Defans':
        return en ? 'DEF' : 'Defans';
      case 'Kaleci':
        return en ? 'GK' : 'Kaleci';
      default:
        return raw;
    }
  }

  String get emptyTalentSearch =>
      en ? 'Search for talents…' : 'Arama yapmak için yazın...';

  String searchActive(String query, String position) => en
      ? 'Search: "$query"\nPosition: $position'
      : 'Arama: "$query"\nPozisyon: $position';

  String get logoutTitle => en ? 'Sign out' : 'Çıkış Yap';

  String get logoutMessage => en
      ? 'Are you sure you want to sign out?'
      : 'Çıkış yapmak istediğinize emin misiniz?';

  String get cancel => en ? 'Cancel' : 'İptal';

  String get confirm => en ? 'Yes' : 'Evet';

  String get profileBadge =>
      en ? 'Young talent / Player' : 'Genç Yetenek / Futbolcu';

  String profileSubtitleForRole(String role) => role == 'Futbolcu'
      ? (en ? 'Player account' : 'Futbolcu hesabı')
      : (en ? 'Scout account' : 'Scout hesabı');

  String get myStatistics => en ? 'Statistics' : 'İstatistiklerim';

  String get analysisHistory => en ? 'Analysis history' : 'Analiz Geçmişi';

  String get settings => en ? 'Settings' : 'Ayarlar';

  String get logout => en ? 'Sign out' : 'Çıkış Yap';

  String openingSoon(String section) =>
      en ? '$section opening soon…' : '$section açılıyor…';

  String get settingsLoadFailed =>
      en ? 'Could not load settings.' : 'Ayarlar şu anda yüklenemedi.';

  String get tryAgain => en ? 'Retry' : 'Tekrar Dene';

  String get favorites => en ? 'Favorites' : 'Favoriler';

  String get myFavorites => en ? 'My favorites' : 'Favorilerim';

  String get addedToFavorites =>
      en ? 'Added to favorites' : 'Favorilere eklendi';

  String get removedFromFavorites =>
      en ? 'Removed from favorites' : 'Favorilerden çıkarıldı';

  String get addToFavorites => en ? 'Add to favorites' : 'Favorilere ekle';

  String get removeFromFavorites =>
      en ? 'Remove from favorites' : 'Favorilerden çıkar';

  String get favoritesEmpty =>
      en ? 'No players in favorites yet' : 'Favorilerinde henüz oyuncu yok';

  String favoritesShareLink(String link) => en
      ? '${AppConstants.appName} favorites: $link'
      : '${AppConstants.appName} favorilerim: $link';

  String get notifications => en ? 'Notifications' : 'Bildirimler';

  String get notificationsSub => en
      ? 'Phone push for analysis, scout ratings and notes. In-app inbox: Profile → Notifications.'
      : 'Telefon bildirimi: analiz, scout puanı, not. Uygulama içi liste: Profil → Bildirimler.';

  String get mobileDataUpload =>
      en ? 'Mobile data uploads' : 'Mobil Veri ile Yükleme';

  String get mobileDataUploadSub => en
      ? 'Allow video upload without Wi‑Fi'
      : 'Wi-Fi dışında video yüklemeye izin ver';

  String get notificationsEnabledSnack => en
      ? 'Phone notifications on. Push will be sent for analysis and scout activity.'
      : 'Telefon bildirimleri açıldı. Analiz ve scout işlemlerinde push gidecek.';

  String get notificationsDisabledSnack => en
      ? 'Phone notifications off. No push on this device; in-app list still available.'
      : 'Telefon bildirimleri kapalı. Push gitmez; Profil → Bildirimler listesi durur.';

  String get mobileUploadEnabledSnack => en
      ? 'You can upload videos on mobile data.'
      : 'Mobil veri ile video yükleyebilirsin.';

  String get mobileUploadDisabledSnack => en
      ? 'Video upload on mobile data is off (Wi-Fi only).'
      : 'Mobil veri yüklemesi kapalı — sadece Wi-Fi.';

  String get mobileUploadBlockedSnack => en
      ? 'Enable mobile data upload in Settings, or connect to Wi-Fi.'
      : 'Mobil veride yüklemek için Ayarlar\'dan izin ver veya Wi-Fi\'ye bağlan.';

  String get autoAnalyze => en ? 'Automatic analysis' : 'Otomatik Analiz';

  String get autoAnalyzeSub => en
      ? 'Start analysis automatically after upload'
      : 'Video yüklenince analiz otomatik başlasın';

  String get uiLanguage => en ? 'Language' : 'Uygulama Dili';

  String get uiLanguageSub => en ? 'Display language' : 'Arayüz dil tercihi';

  String get cameraSimulatorSnack => en
      ? 'Simulator has no camera. Please use the gallery.'
      : 'Simülatörde kamera desteklenmiyor, lütfen Galeriyi kullanın.';

  String get uploadReady => en ? 'Ready' : 'Hazır';

  String get uploadSending =>
      en ? 'Uploading video…' : 'Video sunucuya gönderiliyor...';

  String get uploadAi =>
      en ? 'AI is analyzing…' : 'Yapay Zeka analiz ediyor...';

  String errorServer(int code) =>
      en ? 'Server error: $code' : 'Sunucu hatası: $code';

  String errorGeneric(Object e) =>
      en ? 'Something went wrong: $e' : 'Hata oluştu: $e';

  String get aiAnalysisTitle => en ? 'AI analysis' : 'Yapay Zeka Analizi';

  String get scoutNote => en ? 'Scout note' : 'Scout Notu';

  String get close => en ? 'Close' : 'Kapat';

  String get pickPosition => en ? 'Pick position' : 'Mevki Seçimi';

  String get camera => en ? 'Camera' : 'Kamera';

  String get gallery => en ? 'Gallery' : 'Galeri';

  String get reportNotReady =>
      en ? 'Report not available.' : 'Rapor hazır değil.';

  String instructionForPosition(String key) {
    if (en) {
      switch (key) {
        case 'Forvet':
          return 'Capture shooting, finishing, and tight-space dribbling.';
        case 'Orta Saha':
          return 'Focus on vision, long passing, and ball control.';
        case 'Defans':
          return 'Record 1v1 defending, tackling timing, and aerial duels.';
        case 'Kaleci':
          return 'Record reflex saves, distribution, and footwork.';
        default:
          return '';
      }
    }
    switch (key) {
      case 'Forvet':
        return 'Şut, bitiricilik ve dar alanda dripling yeteneklerini gösteren anları çekin.';
      case 'Orta Saha':
        return 'Oyun görüşü, uzun pas isabeti ve top kontrolü aksiyonlarına odaklanın.';
      case 'Defans':
        return 'Bire bir savunma, top çalma zamanlaması ve hava topu mücadelelerini kaydedin.';
      case 'Kaleci':
        return 'Refleks kurtarışları, yan top hakimiyeti ve ayakla oyun kurma anlarını çekin.';
      default:
        return '';
    }
  }

  String get phoneHint => en ? 'Phone number' : 'Telefon numarası';

  String get playerAgeLabel => en ? 'Age' : 'Yaş';

  String get contactPlayer => en ? 'Contact' : 'İletişime Geç';

  String get whatsAppOpenFailed =>
      en ? 'Could not open WhatsApp for this number.' : 'WhatsApp açılamadı.';

  String get noPhoneOnProfile => en
      ? 'This player has no phone number on record.'
      : 'Bu oyuncu için telefon kaydı yok.';

  String get scoutsMayContactPlayers => en
      ? 'Only scouts can message players.'
      : 'Oyuncuya mesaj sadece scout hesapları için.';

  String whatsAppDraft(String playerName) => en
      ? 'Hello $playerName, reaching out from ${AppConstants.appName}.'
      : 'Merhaba $playerName, ${AppConstants.appName} üzerinden ulaşıyorum.';

  String get playersLoadHint =>
      en ? 'Could not refresh player list.' : 'Oyuncu listesi yüklenemedi.';

  String get tryRefresh => en ? 'Swipe to refresh' : 'Yenilemek için çekin';

  String get rosterEmptyHint => en
      ? 'No players registered in the system yet.'
      : 'Henüz sisteme kayıtlı bir futbolcu bulunmuyor.';

  String get exploreFilterTitle => en ? 'Filter' : 'Filtrele';

  String get exploreFilterEmptyHint => en
      ? 'No players match your filters.'
      : 'Seçtiğiniz filtrelere uygun oyuncu bulunamadı.';

  String get clearFilters => en ? 'Clear filters' : 'Filtreleri temizle';

  String get homeComparePlayersTitle =>
      en ? 'Compare players' : 'Oyuncuları Karşılaştır';

  String get homeComparePlayersSubtitle => en
      ? 'Side-by-side OVR and skills — your sessions or players on Discover.'
      : 'OVR ve becerileri yan yana: kendi oturumların veya Keşfet\'teki oyuncular.';

  String get homeMyAnalyses =>
      en ? 'On Discover' : 'Keşfet\'teki analizlerim';

  String get homeMyAnalysesEmpty => en
      ? 'No active analysis on Discover yet. Complete a session to appear here.'
      : 'Keşfet\'te görünen analizin henüz yok. Oturumu tamamlayınca burada görünür.';

  String get homeQuickUpload => en ? 'Upload' : 'Video yükle';

  String homeOvrRise7d(int delta) =>
      en ? '+$delta OVR in the last 7 days' : 'Son 7 günde +$delta OVR';

  String get homeCompareScoutTitle =>
      en ? 'Compare players' : 'Oyuncu Karşılaştır';

  String get homeCompareScoutSubtitle => en
      ? 'Pick two players; see OVR and skills side by side.'
      : 'İki oyuncu seç; OVR ve becerileri yan yana gör.';

  String get homeCompareScoutEmpty => en
      ? 'No players on Discover to compare yet.'
      : 'Karşılaştırılacak oyuncu henüz yok. Keşfet\'i kontrol edin.';

  String get homeQuickCompare => en ? 'Compare' : 'Karşılaştır';

  String get homeQuickExplore => en ? 'Discover' : 'Keşfet';

  String get homeSeeAllInExplore => en
      ? 'See all in Discover'
      : 'Tümünü Keşfet\'te gör';

  String get pleaseFillFields => en
      ? 'Please fill in all required fields.'
      : 'Lütfen tüm gerekli alanları doldurun.';

  String get passwordMismatch =>
      en ? 'Passwords do not match.' : 'Şifreler eşleşmiyor.';

  String get dashboardPoolPreview =>
      en ? 'Featured Talents' : 'Öne Çıkan Yetenekler';

  String get registeredPlayersSection =>
      en ? 'Registered players' : 'Kayıtlı oyuncular';

  String get tapRetryPlayers => en ? 'Tap to retry' : 'Tekrar dene';
}

class L10nScope extends InheritedWidget {
  const L10nScope({super.key, required this.l10n, required super.child});

  final L10n l10n;

  static L10n of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<L10nScope>();
    assert(scope != null, 'L10nScope not found');
    return scope!.l10n;
  }

  @override
  bool updateShouldNotify(L10nScope oldWidget) =>
      oldWidget.l10n.lang != l10n.lang;
}
