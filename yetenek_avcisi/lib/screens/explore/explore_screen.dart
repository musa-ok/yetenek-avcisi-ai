part of 'package:yetenek_avcisi/main.dart';

Future<void> showExplorePlayerSheet(
  BuildContext context,
  PlayerListItem player,
) async {
  final l = L10nScope.of(context);
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final report = (player.aiScoutReport ?? '').trim();
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.paddingOf(ctx).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                ScoutiqAvatar(
                  name: player.name,
                  imageUrl: player.profileImageUrl,
                  size: 54,
                  ring: true,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        player.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ScoutiqText.title(
                          size: 20,
                          weight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${displayPositionLabel(position: player.position, recommendedPosition: player.recommendedPosition, analysisVersion: player.analysisVersion, en: l.en)} · ${l.yearsOld(player.age)}',
                        style: ScoutiqText.body(size: 13.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  children: [
                    OvrBadge(ovr: player.scoutInfluencedOvr, size: 52),
                    const SizedBox(height: 4),
                    Text('OVR', style: ScoutiqText.overline(size: 9.5)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 18),
            PlayerProfileV2Card(player: player, showTitle: true),
            if (report.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(l.scoutNote, style: ScoutiqText.title(size: 15)),
              const SizedBox(height: 6),
              Text(
                report,
                style: ScoutiqText.body(size: 14, height: 1.55),
              ),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: ScoutiqGhostButton(
                    expanded: true,
                    label: l.en ? 'Full profile' : 'Tam profil',
                    icon: Icons.open_in_new_rounded,
                    onTap: () {
                      Navigator.of(ctx).pop();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              PlayerDetailScreen(player: player),
                        ),
                      );
                    },
                  ),
                ),
                if (canRequestContact()) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: ScoutiqPrimaryButton(
                      height: 52,
                      label: contactActionFor(player).label,
                      icon: contactActionFor(player).icon,
                      onTap: () async {
                        Navigator.of(ctx).pop();
                        await launchWhatsAppForPlayer(context, player);
                      },
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      );
    },
  );
}

/// Keşfet — kompakt yaş / OVR aralığı (tek satır + ince slider).
class _ExploreCompactRangeRow extends StatelessWidget {
  const _ExploreCompactRangeRow({
    required this.title,
    required this.values,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.onChangeEnd,
  });

  final String title;
  final RangeValues values;
  final double min;
  final double max;
  final ValueChanged<RangeValues> onChanged;
  final ValueChanged<RangeValues> onChangeEnd;

  @override
  Widget build(BuildContext context) {
    final start = values.start.round();
    final end = values.end.round();
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 3,
        rangeThumbShape: const RoundRangeSliderThumbShape(enabledThumbRadius: 7),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
        tickMarkShape: const RoundSliderTickMarkShape(tickMarkRadius: 0),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 36,
            child: Text(
              title,
              style: ScoutiqText.label(
                size: 13,
                color: ScoutiqColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: SizedBox(
              height: 36,
              child: RangeSlider(
                values: values,
                min: min,
                max: max,
                divisions: (max - min).round(),
                onChanged: onChanged,
                onChangeEnd: onChangeEnd,
              ),
            ),
          ),
          SizedBox(
            width: 56,
            child: Text(
              '$start–$end',
              textAlign: TextAlign.right,
              style: ScoutiqText.numeric(size: 18),
            ),
          ),
        ],
      ),
    );
  }
}

/// Keşfet — seçilebilir hap (mevki, yükselenler).
class _ExploreFilterPill extends StatelessWidget {
  const _ExploreFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? ScoutiqColors.primary : ScoutiqColors.textSecondary;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? ScoutiqColors.primary.withValues(alpha: 0.14)
              : ScoutiqColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? ScoutiqColors.primary.withValues(alpha: 0.55)
                : ScoutiqColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: ScoutiqText.label(
                size: 13,
                color: fg,
                weight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key, this.initialSearch});

  /// Kayıtlı aramadan açıldıysa filtreler bununla başlar ve ekran
  /// kendi geri düğmeli sayfası olarak gösterilir.
  final SavedSearchItem? initialSearch;

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final TextEditingController _searchController = TextEditingController();
  String? _selectedCity;
  String _query = '';
  String _selectedPosition = 'Tum';
  static const double _ageSliderMin = 14;
  static const double _ageSliderMax = 40;
  static const double _ovrSliderMin = 36;
  static const double _ovrSliderMax = 99;

  RangeValues _ageRange = const RangeValues(_ageSliderMin, _ageSliderMax);
  RangeValues _ovrRange = const RangeValues(_ovrSliderMin, _ovrSliderMax);
  bool _rising7d = false;

  /// En az bu kadar scout tarafından puanlanmış oyuncular (0: hepsi).
  int _minScoutCount = 0;
  bool _filtersExpanded = false;
  int? _catalogPlayerCount;

  /// Bu oturumda gönderilen iletişim isteklerinin yerel durumu.
  final Map<int, String> _contactOverrides = {};

  static const List<String> _positions = [
    'Tum',
    'Forvet',
    'Orta Saha',
    'Defans',
    'Kaleci',
  ];

  late Future<List<PlayerListItem>> _playersFuture;

  void _applySavedSearch(SavedSearchItem search) {
    _selectedPosition = search.position ?? 'Tum';
    _selectedCity = search.city;
    if (search.minAge != null || search.maxAge != null) {
      _ageRange = RangeValues(
        (search.minAge ?? _ageSliderMin).toDouble().clamp(_ageSliderMin, _ageSliderMax),
        (search.maxAge ?? _ageSliderMax).toDouble().clamp(_ageSliderMin, _ageSliderMax),
      );
    }
    if (search.minOvr != null || search.maxOvr != null) {
      _ovrRange = RangeValues(
        (search.minOvr ?? _ovrSliderMin).toDouble().clamp(_ovrSliderMin, _ovrSliderMax),
        (search.maxOvr ?? _ovrSliderMax).toDouble().clamp(_ovrSliderMin, _ovrSliderMax),
      );
    }
    _filtersExpanded = true;
  }

  /// Sunucudaki kayıtlı arama biçimi.
  Map<String, dynamic> _currentFilters() {
    final ageActive =
        _ageRange.start > _ageSliderMin || _ageRange.end < _ageSliderMax;
    final ovrActive =
        _ovrRange.start > _ovrSliderMin || _ovrRange.end < _ovrSliderMax;
    return {
      if (_selectedPosition != 'Tum') 'position': _selectedPosition,
      if (_selectedCity != null) 'city': _selectedCity,
      if (ageActive) 'min_age': _ageRange.start.round(),
      if (ageActive) 'max_age': _ageRange.end.round(),
      if (ovrActive) 'min_ovr': _ovrRange.start.round(),
      if (ovrActive) 'max_ovr': _ovrRange.end.round(),
    };
  }

  Future<void> _saveCurrentSearch() async {
    final filters = _currentFilters();
    final preview = SavedSearchItem(id: 0, name: '', filters: filters);
    final controller = TextEditingController(text: preview.summary);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Aramayı kaydet'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Bu filtrelere uyan yeni bir oyuncu analiz edildiğinde bildirim alırsın.',
              style: ScoutiqText.body(size: 13.5),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: controller,
              autofocus: true,
              maxLength: 80,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Arama adı'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await EngagementApi.createSavedSearch(name: name, filters: filters);
      messenger.showSnackBar(
        SnackBar(content: Text('“$name” kaydedildi. Uyan oyuncuları sana bildireceğiz.')),
      );
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Arama kaydedilemedi.')),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    final initial = widget.initialSearch;
    if (initial != null) _applySavedSearch(initial);
    _playersFuture = _fetchAllPlayers();
    _syncCatalogCount();
    playersRefreshNotifier.addListener(_onPlayersRefreshSignal);
  }

  @override
  void dispose() {
    playersRefreshNotifier.removeListener(_onPlayersRefreshSignal);
    _searchController.dispose();
    super.dispose();
  }

  List<PlayerListItem> _discoverReady(List<PlayerListItem> players) {
    return players
        .where(
          (p) =>
              p.aiScoutReport != null &&
              p.aiScoutReport!.trim().isNotEmpty &&
              p.aiScoutReport != 'Rapor oluşturulamadı',
        )
        .toList();
  }

  Future<List<PlayerListItem>> _fetchAllPlayers() async {
    try {
      final ageActive =
          _ageRange.start > _ageSliderMin || _ageRange.end < _ageSliderMax;
      final ovrActive =
          _ovrRange.start > _ovrSliderMin || _ovrRange.end < _ovrSliderMax;

      final players = await BackendApi.fetchPlayersWithFilters(
        position: _selectedPosition == 'Tum' ? null : _selectedPosition,
        minAge: ageActive ? _ageRange.start.round() : null,
        maxAge: ageActive ? _ageRange.end.round() : null,
        minOvr: ovrActive ? _ovrRange.start.round() : null,
        maxOvr: ovrActive ? _ovrRange.end.round() : null,
        city: _selectedCity,
        rising7d: _rising7d,
      );

      return _discoverReady(players);
    } catch (e) {
      debugPrint('Gerçek oyuncular çekilemedi: $e');
      return [];
    }
  }

  Future<void> _syncCatalogCount() async {
    try {
      final players = await BackendApi.fetchPlayersWithFilters();
      if (!mounted) return;
      setState(() => _catalogPlayerCount = _discoverReady(players).length);
    } catch (_) {
      if (!mounted) return;
      setState(() => _catalogPlayerCount = 0);
    }
  }

  bool _hasActiveFilters() {
    return _query.isNotEmpty ||
        _selectedCity != null ||
        _selectedPosition != 'Tum' ||
        _ageRange.start > _ageSliderMin ||
        _ageRange.end < _ageSliderMax ||
        _ovrRange.start > _ovrSliderMin ||
        _ovrRange.end < _ovrSliderMax ||
        _rising7d ||
        _minScoutCount > 0;
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _selectedCity = null;
      _selectedPosition = 'Tum';
      _ageRange = const RangeValues(_ageSliderMin, _ageSliderMax);
      _ovrRange = const RangeValues(_ovrSliderMin, _ovrSliderMax);
      _rising7d = false;
      _minScoutCount = 0;
    });
    _refresh();
  }

  void _onPlayersRefreshSignal() {
    if (!mounted) return;
    final next = _fetchAllPlayers();
    setState(() {
      _playersFuture = next;
    });
    unawaited(_syncCatalogCount());
  }

  Future<void> _refresh() async {
    final next = _fetchAllPlayers();
    if (!mounted) return;
    setState(() {
      _playersFuture = next;
    });
    await Future.wait([next, _syncCatalogCount()]);
  }

  List<PlayerListItem> _applyFilter(List<PlayerListItem> raw) {
    return raw.where((p) {
      if (_selectedPosition != 'Tum' &&
          p.position.trim() != _selectedPosition) {
        return false;
      }
      if (p.scoutCountForRating < _minScoutCount) return false;
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return p.name.toLowerCase().contains(q) ||
          p.position.toLowerCase().contains(q);
    }).toList();
  }

  Widget _buildExpandedFilters() {
    return ScoutiqCard(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String?>(
            value: _selectedCity,
            isExpanded: true,
            dropdownColor: ScoutiqColors.surfaceLight,
            borderRadius: BorderRadius.circular(16),
            style: ScoutiqText.body(
              size: 15,
              color: ScoutiqColors.textPrimary,
              weight: FontWeight.w500,
            ),
            icon: const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: ScoutiqColors.textSecondary,
            ),
            decoration: const InputDecoration(
              hintText: 'Şehir seç',
              fillColor: ScoutiqColors.backgroundElevated,
              prefixIcon: Icon(Icons.location_on_outlined, size: 20),
              contentPadding: EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('Tüm şehirler'),
              ),
              ...TurkishCities.all.map(
                (city) => DropdownMenuItem<String?>(
                  value: city,
                  child: Text(city),
                ),
              ),
            ],
            onChanged: (value) {
              setState(() => _selectedCity = value);
              _refresh();
            },
          ),
          const SizedBox(height: 8),
          _ExploreCompactRangeRow(
            title: 'Yaş',
            values: _ageRange,
            min: _ageSliderMin,
            max: _ageSliderMax,
            onChanged: (v) => setState(() => _ageRange = v),
            onChangeEnd: (_) => _refresh(),
          ),
          _ExploreCompactRangeRow(
            title: 'OVR',
            values: _ovrRange,
            min: _ovrSliderMin,
            max: _ovrSliderMax,
            onChanged: (v) => setState(() => _ovrRange = v),
            onChangeEnd: (_) => _refresh(),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Scout puanı',
                  style: ScoutiqText.label(
                    size: 13,
                    color: ScoutiqColors.textSecondary,
                  ),
                ),
              ),
              for (final option in const [
                (label: 'Tümü', min: 0),
                (label: '1+', min: 1),
                (label: '3+', min: 3),
              ]) ...[
                const SizedBox(width: 6),
                _ExploreFilterPill(
                  label: option.label,
                  selected: _minScoutCount == option.min,
                  onTap: () => setState(() => _minScoutCount = option.min),
                ),
              ],
            ],
          ),
          if ((currentUserNotifier.value?.role ?? '').toLowerCase() == 'scout') ...[
            const Divider(height: 20),
            TextButton.icon(
              onPressed: _saveCurrentSearch,
              icon: const Icon(Icons.bookmark_add_outlined, size: 19),
              label: const Text('Bu aramayı kaydet ve bildirim al'),
            ),
          ] else
            const SizedBox(height: 4),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = _buildBody(context);
    final initial = widget.initialSearch;
    if (initial == null) return body;
    return Scaffold(
      appBar: AppBar(titleSpacing: 0, title: Text(initial.name)),
      body: body,
    );
  }

  Widget _buildBody(BuildContext context) {
    const horizontal = ScoutiqSpace.page;
    final l = L10nScope.of(context);
    final filtersActive = _hasActiveFilters();
    final bottomInset = MediaQuery.paddingOf(context).bottom + 24;

    return SafeArea(
      bottom: false,
      child: FutureBuilder<List<PlayerListItem>>(
        future: _playersFuture,
        builder: (context, snap) {
          final loading =
              snap.connectionState == ConnectionState.waiting && !snap.hasData;
          final filtered = _applyFilter(snap.data ?? []);
          final filterNoResults =
              filtersActive || (_catalogPlayerCount ?? 0) > 0;
          final count = _catalogPlayerCount;

          return RefreshIndicator(
            color: ScoutiqColors.primary,
            backgroundColor: ScoutiqColors.surfaceLight,
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: EdgeInsets.fromLTRB(
                horizontal,
                10,
                horizontal,
                bottomInset,
              ),
              children: [
                ScoutiqPageTitle(
                  title: widget.initialSearch == null ? l.tabDiscover : 'Sonuçlar',
                  subtitle: count == null || count == 0
                      ? null
                      : '$count analiz edilmiş oyuncu',
                  actions: [
                    ScoutiqIconButton(
                      icon: Icons.emoji_events_outlined,
                      tooltip: 'Sıralama',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const LeaderboardScreen(),
                        ),
                      ),
                    ),
                    ScoutiqIconButton(
                      icon: _filtersExpanded
                          ? Icons.close_rounded
                          : Icons.tune_rounded,
                      tooltip: l.exploreFilterTitle,
                      showDot: filtersActive && !_filtersExpanded,
                      color: filtersActive
                          ? ScoutiqColors.primary
                          : ScoutiqColors.textPrimary,
                      onTap: () => setState(
                        () => _filtersExpanded = !_filtersExpanded,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onChanged: (value) => setState(() => _query = value.trim()),
                  style: ScoutiqText.body(
                    size: 15.5,
                    color: ScoutiqColors.textPrimary,
                    weight: FontWeight.w500,
                    height: 1.25,
                  ),
                  decoration: InputDecoration(
                    hintText: l.searchHint,
                    prefixIcon: const Icon(Icons.search_rounded, size: 21),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 38,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    physics: const BouncingScrollPhysics(),
                    children: [
                      for (final position in _positions) ...[
                        _ExploreFilterPill(
                          label: l.posChip(position),
                          selected: _selectedPosition == position,
                          onTap: () {
                            setState(() => _selectedPosition = position);
                            _refresh();
                          },
                        ),
                        const SizedBox(width: 8),
                      ],
                      _ExploreFilterPill(
                        label: l.en ? 'Rising' : 'Yükselenler',
                        icon: Icons.trending_up_rounded,
                        selected: _rising7d,
                        onTap: () {
                          setState(() => _rising7d = !_rising7d);
                          _refresh();
                        },
                      ),
                    ],
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: _filtersExpanded
                      ? Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: _buildExpandedFilters(),
                        )
                      : const SizedBox(width: double.infinity),
                ),
                const SizedBox(height: 18),
                if (loading)
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: ScoutHomeListSkeleton(),
                  )
                else if (snap.hasError)
                  ScoutiqEmptyState(
                    icon: Icons.wifi_off_rounded,
                    title: l.playersLoadHint,
                    actionLabel: l.tryAgain,
                    onAction: _refresh,
                  )
                else if (filtered.isEmpty)
                  ScoutiqEmptyState(
                    icon: filterNoResults
                        ? Icons.filter_alt_off_outlined
                        : Icons.person_search_rounded,
                    title: filterNoResults
                        ? l.exploreFilterEmptyHint
                        : l.rosterEmptyHint,
                    actionLabel: filterNoResults ? l.clearFilters : null,
                    onAction: filterNoResults ? _resetFilters : null,
                  )
                else
                  ...filtered.map((raw) {
                    final override = _contactOverrides[raw.id];
                    final player = override == null
                        ? raw
                        : raw.copyWith(contactStatus: override);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: ExplorePlayerCard(
                        player: player,
                        onOpenSheet: () =>
                            showExplorePlayerSheet(context, player),
                        onQuickContact: () async {
                          final status =
                              await launchWhatsAppForPlayer(context, player);
                          if (status != null && mounted) {
                            setState(() => _contactOverrides[raw.id] = status);
                          }
                        },
                        risingBadge: player.rising7d,
                        yearsOldLabel: l.yearsOld,
                        positionLine: l.positionLine,
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }
}
