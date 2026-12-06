part of 'package:yetenek_avcisi/main.dart';

class PlayerDetailScreen extends StatefulWidget {
  final PlayerListItem player;
  const PlayerDetailScreen({super.key, required this.player});

  @override
  State<PlayerDetailScreen> createState() => _PlayerDetailScreenState();
}

class _PlayerDetailScreenState extends State<PlayerDetailScreen> {
  late VideoPlayerController _controller;
  bool _isError = false;
  final GlobalKey _fifaCardKey = GlobalKey();
  late PlayerRatingSummary _ratingSummary;
  late PlayerListItem _player;
  List<PlayerListItem> _comparePool = [];
  bool _isSubmittingRating = false;
  bool _isSharingCard = false;
  List<String> _allVideoUrls = [];
  List<ScoutRating> _scoutRatings = [];
  bool _alreadyRated = false;
  int _ratingCount = 0;
  bool _isInShortlist = false;
  int? _favoriteShortlistId;
  bool _favoriteBusy = false;

  @override
  void initState() {
    super.initState();
    _player = widget.player;
    debugPrint('[CARD] Player: ${_player.name}, ID: ${_player.id}');
    debugPrint('[CARD] Player pac=${_player.pac} sho=${_player.sho} pas=${_player.pas}');
    _ratingSummary = PlayerRatingSummary.fromMultiVideoPlayer(_player);
    debugPrint('[CARD] RatingSummary: pac=${_ratingSummary.pac} sho=${_ratingSummary.sho} pas=${_ratingSummary.pas}');
    // Kullanıcının yüklediği gerçek video URL'sini kullan
    String videoUrl;
    final rawUrl = widget.player.videoUrl;
    if (rawUrl != null && rawUrl.isNotEmpty) {
      if (rawUrl.contains('/static/videos/')) {
        final filename = rawUrl.split('/').last;
        videoUrl = '$kApiBaseUrl/video/$filename';
      } else if (rawUrl.startsWith('http://') || rawUrl.startsWith('https://')) {
        videoUrl = rawUrl;
      } else if (rawUrl.startsWith('/')) {
        videoUrl = '$kApiBaseUrl$rawUrl';
      } else {
        videoUrl = '$kApiBaseUrl/$rawUrl';
      }
    } else {
      videoUrl = "$kApiBaseUrl/static/deneme_video.mp4";
    }
    debugPrint('[VIDEO] PlayerDetail video URL: $videoUrl');

    _controller = VideoPlayerController.networkUrl(Uri.parse(videoUrl))
      ..initialize()
          .then((_) {
            setState(() {});
          })
          .catchError((e) {
            setState(() => _isError = true);
          });
    _loadPlayerRatings();
    _loadAllVideoUrls();
    _loadScoutRatings();
    _loadEnrichedDetail();
    _loadShortlistMembership();
  }

  Future<void> _loadShortlistMembership() async {
    final role = (currentUserNotifier.value?.role ?? '').trim().toLowerCase();
    if (role != 'scout') return;
    try {
      final lists = await BackendApi.fetchMyShortlists();
      if (!mounted) return;
      int? listId;
      var inList = false;
      for (final sl in lists) {
        for (final it in sl.items) {
          if (it.playerId == _player.id && it.source == _player.source) {
            inList = true;
            listId = sl.id;
            break;
          }
        }
        if (inList) break;
      }
      setState(() {
        _isInShortlist = inList;
        _favoriteShortlistId = listId;
      });
    } catch (_) {}
  }

  Future<void> _loadEnrichedDetail() async {
    try {
      final detail = await BackendApi.fetchPlayerDetail(_player.id);
      final pool = await BackendApi.fetchPlayers();
      if (!mounted) return;
      setState(() {
        _player = detail.player;
        _comparePool = pool;
        _ratingSummary = detail.rating;
        _alreadyRated = detail.rating.currentUserHasRated;
        _ratingCount = detail.rating.ratingCount;
      });
    } catch (_) {}
  }

  Future<void> _toggleFavorite() async {
    final role = (currentUserNotifier.value?.role ?? '').trim().toLowerCase();
    if (role != 'scout' || _favoriteBusy) return;
    setState(() => _favoriteBusy = true);
    final l = L10nScope.of(context);
    try {
      if (_isInShortlist) {
        var listId = _favoriteShortlistId;
        if (listId == null) {
          await _loadShortlistMembership();
          listId = _favoriteShortlistId;
        }
        if (listId == null) return;
        await BackendApi.removeFromShortlist(
          shortlistId: listId,
          playerId: _player.id,
          source: _player.source,
        );
        if (!mounted) return;
        setState(() {
          _isInShortlist = false;
          _favoriteShortlistId = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l.removedFromFavorites,
              style: const TextStyle(color: Colors.white),
            ),
            backgroundColor: const Color(0xFF212C3F),
          ),
        );
      } else {
        var lists = await BackendApi.fetchMyShortlists();
        if (lists.isEmpty) {
          lists = await BackendApi.fetchMyShortlists();
        }
        if (lists.isEmpty) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Favori listesi bulunamadı.')),
          );
          return;
        }
        final listId = lists.first.id;
        await BackendApi.addToShortlist(
          shortlistId: listId,
          playerId: _player.id,
          source: _player.source,
        );
        if (!mounted) return;
        setState(() {
          _isInShortlist = true;
          _favoriteShortlistId = listId;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l.addedToFavorites,
              style: const TextStyle(color: Colors.white),
            ),
            backgroundColor: const Color(0xFF212C3F),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _favoriteBusy = false);
    }
  }

  Future<void> _loadScoutRatings() async {
    try {
      final res = await ApiClient.get('/players/detail/${_player.id}');
      if (res.statusCode != 200) return;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final rawList = (data['scout_ratings'] as List? ?? []);
      final ratings = rawList.map((r) => ScoutRating.fromJson(Map<String, dynamic>.from(r as Map))).toList();
      final currentUserId = currentUserNotifier.value?.id;
      final myRating = currentUserId != null
          ? rawList.any((r) => (r as Map)['reviewer_id'] == currentUserId || (r as Map)['is_mine'] == true)
          : false;
      if (mounted) {
        setState(() {
          _scoutRatings = ratings;
          _alreadyRated = myRating;
        });
      }
    } catch (_) {}
  }

  Future<void> _loadAllVideoUrls() async {
    try {
      final res = await ApiClient.get('/players/multivideo/${_player.id}');
      if (res.statusCode != 200) return;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final videos = (data['videos'] as List? ?? []);
      final urls = videos
          .where((v) => v['url'] != null && (v['url'] as String).isNotEmpty)
          .map<String>((v) {
            final raw = v['url'] as String;
            return raw.startsWith('http') ? raw : '$kApiBaseUrl$raw';
          })
          .toList();
      if (mounted && urls.isNotEmpty) {
        setState(() => _allVideoUrls = urls);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadPlayerRatings() async {
    try {
      final summary = await BackendApi.fetchPlayerRatingSummary(
        _player.id,
      );
      if (!mounted) return;
      setState(() {
        _ratingSummary = PlayerRatingSummary(
          ovr: summary.ovr,
          pac: summary.pac,
          sho: summary.sho,
          pas: summary.pas,
          dri: summary.dri,
          def: summary.def,
          phy: summary.phy,
          profileImageUrl:
              summary.profileImageUrl ?? _player.profileImageUrl,
        );
      });
    } catch (_) {
      // Keep screen functional with existing list values.
    }
  }

  Future<void> _openRateDialog() async {
    final role = (currentUserNotifier.value?.role ?? '').trim().toLowerCase();
    if (role == 'pending_scout') {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Scout hesabınız henüz onaylanmadı. Puan vermek için admin onayını bekleyin.'),
        ),
      );
      return;
    }
    if (role != 'scout') {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sadece onaylı Scout hesapları puan verebilir.'),
        ),
      );
      return;
    }

    int pac = _ratingSummary.pac == 0 ? 60 : _ratingSummary.pac;
    int sho = _ratingSummary.sho == 0 ? 60 : _ratingSummary.sho;
    int pas = _ratingSummary.pas == 0 ? 60 : _ratingSummary.pas;
    int dri = _ratingSummary.dri == 0 ? 60 : _ratingSummary.dri;
    int def = _ratingSummary.def == 0 ? 60 : _ratingSummary.def;
    int phy = _ratingSummary.phy == 0 ? 60 : _ratingSummary.phy;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF10161F),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            Widget buildSlider(
              String label,
              int value,
              ValueChanged<int> onChanged,
            ) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '$value',
                        style: const TextStyle(
                          color: kPitchGreen,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    min: 1,
                    max: 99,
                    divisions: 98,
                    value: value.toDouble(),
                    activeColor: kPitchGreen,
                    inactiveColor: Colors.white24,
                    label: '$value',
                    onChanged: (v) => onChanged(v.round()),
                  ),
                ],
              );
            }

            return SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.only(
                  left: 20,
                  right: 20,
                  top: 20,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 20,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Oyuncuyu Puanla',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Spacer(),
                          if (_isSubmittingRating)
                            const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: kPitchGreen,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      buildSlider(
                        'PAC (Hiz)',
                        pac,
                        (v) => setSheetState(() => pac = v),
                      ),
                      buildSlider(
                        'SHO (Sut)',
                        sho,
                        (v) => setSheetState(() => sho = v),
                      ),
                      buildSlider(
                        'PAS (Pas)',
                        pas,
                        (v) => setSheetState(() => pas = v),
                      ),
                      buildSlider(
                        'DRI (Dripling)',
                        dri,
                        (v) => setSheetState(() => dri = v),
                      ),
                      buildSlider(
                        'DEF (Defans)',
                        def,
                        (v) => setSheetState(() => def = v),
                      ),
                      buildSlider(
                        'PHY (Fizik)',
                        phy,
                        (v) => setSheetState(() => phy = v),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _isSubmittingRating
                              ? null
                              : () async {
                                  setState(() => _isSubmittingRating = true);
                                  try {
                                    final result = await BackendApi.ratePlayer(
                                      playerId: _player.id,
                                      source: _player.source,
                                      payload: PlayerRatingPayload(
                                        pac: pac,
                                        sho: sho,
                                        pas: pas,
                                        dri: dri,
                                        def: def,
                                        phy: phy,
                                      ),
                                    );
                                    if (!mounted) return;
                                    setState(() {
                                      _ratingSummary = PlayerRatingSummary(
                                        ovr: result.ovr,
                                        pac: result.pac,
                                        sho: result.sho,
                                        pas: result.pas,
                                        dri: result.dri,
                                        def: result.def,
                                        phy: result.phy,
                                        profileImageUrl:
                                            result.profileImageUrl ??
                                            _ratingSummary.profileImageUrl,
                                      );
                                      _alreadyRated = true;
                                    });
                                    // Scout ratings listesini yenile
                                    _loadScoutRatings();
                                    Navigator.pop(context);
                                    ScaffoldMessenger.of(
                                      this.context,
                                    ).showSnackBar(
                                      const SnackBar(
                                        backgroundColor: ScoutiqColors.successContainer,
                                        content: Text('✅ Puanlama kaydedildi!'),
                                      ),
                                    );
                                  } catch (e) {
                                    if (!mounted) return;
                                    final isAlreadyRated = e.toString().contains('409') || e.toString().contains('zaten');
                                    if (isAlreadyRated) setState(() => _alreadyRated = true);
                                    Navigator.pop(context);
                                    ScaffoldMessenger.of(
                                      this.context,
                                    ).showSnackBar(
                                      SnackBar(
                                        backgroundColor: isAlreadyRated ? ScoutiqColors.warning : ScoutiqColors.error,
                                        content: Text(isAlreadyRated
                                            ? '⚠️ Bu oyuncuya zaten puan verdiniz.'
                                            : 'Puan kaydedilemedi: $e'),
                                      ),
                                    );
                                  } finally {
                                    if (mounted) {
                                      setState(
                                        () => _isSubmittingRating = false,
                                      );
                                    }
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: kPitchGreen,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'Kaydet',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildScoutEvaluationCard(PlayerListItem p) {
    final report = (p.aiScoutReport ?? '').trim();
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
                    Text('AI Scout Notu', style: ScoutiqText.title(size: 16)),
                    const SizedBox(height: 2),
                    Text(
                      L10nScope.of(context).scoutNote,
                      style: ScoutiqText.body(size: 12.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            report.isNotEmpty ? report : L10nScope.of(context).reportNotReady,
            style: ScoutiqText.body(
              size: 15,
              color: ScoutiqColors.textPrimary.withValues(alpha: 0.86),
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _shareFifaCard() async {
    if (_isSharingCard) return;
    setState(() => _isSharingCard = true);
    try {
      final boundary =
          _fifaCardKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) {
        throw Exception('Kart görüntüsü hazır değil.');
      }
      final pixelRatio = MediaQuery.of(context).devicePixelRatio * 2;
      final image = await boundary.toImage(pixelRatio: pixelRatio);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw Exception('Kart görüntüsü oluşturulamadı.');
      }
      final rawBytes = byteData.buffer.asUint8List();
      final watermarked = await FifaShareImage.addWatermark(rawBytes);
      if (!mounted) return;

      final choice = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: kElevatedCard,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.crop_square, color: kPitchGreen),
                title: const Text('Kare paylaş (Instagram / WhatsApp)'),
                onTap: () => Navigator.pop(ctx, 'square'),
              ),
              ListTile(
                leading: const Icon(Icons.phone_iphone, color: kPitchGreen),
                title: const Text('Story formatı (9:16)'),
                onTap: () => Navigator.pop(ctx, 'story'),
              ),
            ],
          ),
        ),
      );
      if (choice == null || !mounted) return;

      final dir = await getTemporaryDirectory();
      final ts = DateTime.now().millisecondsSinceEpoch;
      Uint8List shareBytes = watermarked;
      if (choice == 'story') {
        shareBytes = await FifaShareImage.toStoryFormat(watermarked);
      }
      final file = File('${dir.path}/fifa_share_${_player.id}_$ts.png');
      await file.writeAsBytes(shareBytes);

      final screenSize = MediaQuery.of(context).size;
      final shareOrigin = Rect.fromCenter(
        center: Offset(screenSize.width / 2, screenSize.height / 2),
        width: 100,
        height: 100,
      );
      final deepLink = 'yetenekavcisi://player/${_player.id}';

      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/png')],
        text: '${_player.name} · ${AppConstants.appName}\n$deepLink',
        sharePositionOrigin: shareOrigin,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Paylaşım başarısız: $e')));
    } finally {
      if (mounted) {
        setState(() => _isSharingCard = false);
      }
    }
  }

  void _openVideos({Duration? startAt}) {
    final urls = _allVideoUrls.isNotEmpty
        ? _allVideoUrls
        : () {
            final rawUrl = _player.videoUrl;
            if (rawUrl == null || rawUrl.isEmpty) return <String>[];
            final u = rawUrl.startsWith('http') ? rawUrl : '$kApiBaseUrl$rawUrl';
            return [u];
          }();
    if (urls.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FullscreenMultiVideoPlayer(
          videoUrls: urls,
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
    final l = L10nScope.of(context);
    final isScout =
        (currentUserNotifier.value?.role ?? '').trim().toLowerCase() == 'scout';
    final position = displayPositionLabel(
      position: p.position,
      recommendedPosition: p.recommendedPosition,
      analysisVersion: p.analysisVersion,
      en: l.en,
    );

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            icon: const Icon(Icons.compare_arrows_rounded),
            tooltip: l.homeQuickCompare,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PlayerCompareScreen(
                  playerA: p,
                  allPlayers: _comparePool,
                ),
              ),
            ),
          ),
          if (isScout)
            IconButton(
              icon: Icon(
                _isInShortlist
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: _isInShortlist
                    ? ScoutiqColors.primary
                    : ScoutiqColors.textPrimary,
              ),
              tooltip: _isInShortlist
                  ? l.removeFromFavorites
                  : l.addToFavorites,
              onPressed: _favoriteBusy ? null : _toggleFavorite,
            ),
          const SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar: isScout
          ? DecoratedBox(
              decoration: const BoxDecoration(
                color: ScoutiqColors.background,
                border: Border(top: BorderSide(color: ScoutiqColors.border)),
              ),
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: ScoutiqPrimaryButton(
                    label: contactActionFor(p).label,
                    icon: contactActionFor(p).icon,
                    onTap: () async {
                      final status = await launchWhatsAppForPlayer(context, p);
                      if (status != null && mounted) {
                        setState(
                          () => _player = _player.copyWith(contactStatus: status),
                        );
                      }
                    },
                  ),
                ),
              ),
            )
          : null,
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ScoutiqAvatar(
                  name: p.name,
                  imageUrl: p.profileImageUrl,
                  size: 60,
                  ring: true,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ScoutiqText.display(size: 24),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ScoutiqTag(
                            label: position,
                            icon: Icons.sports_soccer_rounded,
                            color: ScoutiqColors.primary,
                            dense: true,
                          ),
                          ScoutiqTag(label: l.yearsOld(p.age), dense: true),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            RepaintBoundary(
              key: _fifaCardKey,
              child: FifaCardWidget(player: p),
            ),
            const SizedBox(height: 12),
            CombinedOvrStrip(
              aiOvr: p.fifaCardOvr,
              displayOvr: p.scoutInfluencedOvr,
              communityOvr: p.communityOvr,
              scoutCount: p.scoutCountForRating,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isSharingCard ? null : _shareFifaCard,
                    icon: _isSharingCard
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.ios_share_rounded, size: 18),
                    label: Text(l.en ? 'Share card' : 'Kartı paylaş'),
                  ),
                ),
                if (isScout) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _isSubmittingRating ? null : _openRateDialog,
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            ScoutiqColors.primary.withValues(alpha: 0.14),
                        foregroundColor: ScoutiqColors.primary,
                      ),
                      icon: Icon(
                        _alreadyRated
                            ? Icons.check_circle_rounded
                            : Icons.star_rounded,
                        size: 18,
                      ),
                      label: Text(
                        _alreadyRated ? 'Puanı Güncelle' : 'Puan Ver',
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (isScout && (_alreadyRated || _ratingCount > 0)) ...[
              const SizedBox(height: 10),
              Text(
                [
                  if (_ratingCount > 0)
                    'Topluluk puanı: $_ratingCount scout değerlendirmesi',
                  if (_alreadyRated) 'Bu oyuncuya daha önce puan verdiniz',
                ].join(' · '),
                textAlign: TextAlign.center,
                style: ScoutiqText.body(
                  size: 12.5,
                  color: ScoutiqColors.textMuted,
                ),
              ),
            ],
            const SizedBox(height: 22),
            PlayerProfileV2Section(
              player: p,
              canEdit: currentUserNotifier.value?.id != null &&
                  p.userId != null &&
                  currentUserNotifier.value!.id == p.userId,
              onUpdated: (updated) => setState(() => _player = updated),
            ),
            const SizedBox(height: 16),
            ScoutNotesSection(
              playerId: p.id,
              source: p.source,
              ratings: _scoutRatings.isNotEmpty ? _scoutRatings : p.scoutRatings,
            ),
            const SizedBox(height: 16),
            if (p.moments.isNotEmpty) ...[
              MomentsCard(
                moments: p.moments,
                onOpen: (m) => _openVideos(startAt: m.position),
              ),
              const SizedBox(height: 16),
            ],
            _buildScoutEvaluationCard(p),
            if (p.source == 'multivideo' &&
                p.slotBreakdown.isNotEmpty &&
                p.analysisVersion != 'highlight_v1') ...[
              const SizedBox(height: 16),
              SlotBreakdownCard(breakdown: p.slotBreakdown),
            ],
            if (p.source == 'multivideo') ...[
              const SizedBox(height: 16),
              SmartSummaryCard(playerId: p.id),
            ],
            const SizedBox(height: 26),
            ScoutiqSectionHeader(title: l.en ? 'Video' : 'Video'),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: _openVideos,
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: ScoutiqColors.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _isError
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.videocam_off_outlined,
                                color: ScoutiqColors.textMuted,
                                size: 28,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Video yüklenemedi',
                                style: ScoutiqText.body(size: 13.5),
                              ),
                            ],
                          ),
                        )
                      : _controller.value.isInitialized
                      ? Stack(
                          alignment: Alignment.center,
                          children: [
                            VideoPlayer(_controller),
                            _VideoControls(controller: _controller),
                          ],
                        )
                      : const Center(child: CircularProgressIndicator()),
                ),
              ),
            ),
            if (!isScout) const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

/// Türkçe büyük harf dönüşümü (i → İ, ı → I).
String scoutiqUpper(String value) =>
    value.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();

/// Paylaşılabilir oyuncu kartı.
class FifaCardWidget extends StatelessWidget {
  const FifaCardWidget({
    super.key,
    required this.player,
  });

  final PlayerListItem player;

  @override
  Widget build(BuildContext context) {
    final cardOvr = player.fifaCardOvr;
    final six = player.fifaSix;
    final position = displayPositionLabel(
      position: player.position,
      recommendedPosition: player.recommendedPosition,
      analysisVersion: player.analysisVersion,
    );
    final stats = <(String, int)>[
      ('HIZ', six.pace ?? cardOvr),
      ('ŞUT', six.finishing ?? cardOvr),
      ('PAS', six.passing ?? cardOvr),
      ('DRİ', six.dribbling ?? cardOvr),
      ('DEF', six.defending ?? cardOvr),
      ('FİZ', six.strength ?? cardOvr),
    ];
    final photo = (player.profileImageUrl ?? '').trim();

    return Container(
      padding: const EdgeInsets.all(1.4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFF4C95D),
            Color(0x33F4C95D),
            Color(0x1AFFFFFF),
            Color(0xFF00E88A),
          ],
          stops: [0.0, 0.35, 0.7, 1.0],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 30,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24.6),
        child: Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1A2130), Color(0xFF0B1017)],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                top: -90,
                right: -70,
                child: IgnorePointer(
                  child: Container(
                    width: 260,
                    height: 260,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          ScoutiqColors.gold.withValues(alpha: 0.20),
                          ScoutiqColors.gold.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ShaderMask(
                                blendMode: BlendMode.srcIn,
                                shaderCallback: (rect) =>
                                    ScoutiqGradients.gold.createShader(rect),
                                child: Text(
                                  '$cardOvr',
                                  style: ScoutiqText.numeric(
                                    size: 76,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                scoutiqUpper(position),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: ScoutiqText.overline(
                                  size: 12,
                                  color: ScoutiqColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 104,
                          height: 104,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(22),
                            color: Colors.white.withValues(alpha: 0.05),
                            border: Border.all(
                              color: ScoutiqColors.gold.withValues(alpha: 0.35),
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          alignment: Alignment.center,
                          child: photo.isEmpty
                              ? _FifaInitials(name: player.name)
                              : demoAssetFor(photo) != null
                              ? Image.asset(
                                  demoAssetFor(photo)!,
                                  width: 104,
                                  height: 104,
                                  fit: BoxFit.cover,
                                )
                              : Image.network(
                                  photo,
                                  width: 104,
                                  height: 104,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      _FifaInitials(name: player.name),
                                ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      scoutiqUpper(player.name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ScoutiqText.title(
                        size: 21,
                        weight: FontWeight.w800,
                      ).copyWith(letterSpacing: 0.4),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      height: 1,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            ScoutiqColors.gold.withValues(alpha: 0.55),
                            ScoutiqColors.gold.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        for (final entry in stats)
                          Expanded(child: _FifaStatColumn(stat: entry)),
                      ],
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

class _FifaInitials extends StatelessWidget {
  const _FifaInitials({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Text(
      ScoutiqAvatar.initialsOf(name),
      style: ScoutiqText.display(
        size: 38,
        color: ScoutiqColors.gold.withValues(alpha: 0.9),
      ),
    );
  }
}

class _FifaStatColumn extends StatelessWidget {
  const _FifaStatColumn({required this.stat});

  final (String, int) stat;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${stat.$2}',
          style: ScoutiqText.numeric(size: 26, color: ScoutiqColors.textPrimary),
        ),
        const SizedBox(height: 4),
        Text(
          stat.$1,
          style: ScoutiqText.overline(
            size: 10,
            color: ScoutiqColors.gold.withValues(alpha: 0.85),
          ),
        ),
      ],
    );
  }
}

// === VIDEO CONTROLS ===

class _VideoControls extends StatefulWidget {
  final VideoPlayerController controller;
  const _VideoControls({required this.controller});

  @override
  State<_VideoControls> createState() => _VideoControlsState();
}

class _VideoControlsState extends State<_VideoControls> {
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        setState(() {
          widget.controller.value.isPlaying
              ? widget.controller.pause()
              : widget.controller.play();
        });
      },
      child: Container(
        color: Colors.transparent,
        child: Icon(
          widget.controller.value.isPlaying
              ? Icons.pause_circle_filled
              : Icons.play_circle_filled,
          color: kPitchGreen.withValues(alpha: 0.8),
          size: 60,
        ),
      ),
    );
  }
}

// ==========================================
// POZISYONA OZEL ADIM ADIM ANALIZ EKRANLARI
// ==========================================
