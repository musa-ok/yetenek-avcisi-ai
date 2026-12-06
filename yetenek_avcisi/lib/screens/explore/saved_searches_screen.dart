import 'package:flutter/material.dart';
import 'package:yetenek_avcisi/app_services.dart';
import 'package:yetenek_avcisi/core/theme/scoutiq_theme.dart';
import 'package:yetenek_avcisi/main.dart' show ExploreScreen;
import 'package:yetenek_avcisi/services/engagement_api.dart';
import 'package:yetenek_avcisi/widgets/design/scoutiq_ui.dart';

/// Scout'un kayıtlı aramaları; uyan yeni oyuncu çıkınca bildirim gider.
class SavedSearchesScreen extends StatefulWidget {
  const SavedSearchesScreen({super.key});

  @override
  State<SavedSearchesScreen> createState() => _SavedSearchesScreenState();
}

class _SavedSearchesScreenState extends State<SavedSearchesScreen> {
  late Future<List<SavedSearchItem>> _future = EngagementApi.savedSearches();

  Future<void> _reload() async {
    final next = EngagementApi.savedSearches();
    setState(() {
      _future = next;
    });
    await next;
  }

  Future<void> _delete(SavedSearchItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Aramayı sil'),
        content: Text(
          '“${item.name}” silinsin mi? Artık bildirim almayacaksın.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: ScoutiqColors.error),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await EngagementApi.deleteSavedSearch(item.id);
      await _reload();
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(titleSpacing: 0, title: const Text('Kayıtlı aramalar')),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: FutureBuilder<List<SavedSearchItem>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting &&
                !snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final items = snap.data ?? const [];
            if (snap.hasError || items.isEmpty) {
              return ListView(
                children: [
                  const SizedBox(height: 120),
                  snap.hasError
                      ? ScoutiqEmptyState(
                          icon: Icons.wifi_off_rounded,
                          title: 'Aramalar yüklenemedi',
                          actionLabel: 'Tekrar dene',
                          onAction: _reload,
                        )
                      : const ScoutiqEmptyState(
                          icon: Icons.bookmark_add_outlined,
                          title: 'Henüz kayıtlı araman yok',
                          message:
                              'Keşfet\'te filtreleri aç ve "Bu aramayı kaydet" de. Uyan yeni bir oyuncu analiz edildiğinde sana bildirim gelir.',
                        ),
                ],
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final item = items[i];
                return ScoutiqCard(
                  radius: 18,
                  padding: const EdgeInsets.fromLTRB(16, 14, 6, 14),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ExploreScreen(initialSearch: item),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: ScoutiqColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: const Icon(
                          Icons.notifications_active_outlined,
                          color: ScoutiqColors.primary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item.name, style: ScoutiqText.title(size: 15)),
                            const SizedBox(height: 3),
                            Text(
                              item.summary,
                              style: ScoutiqText.body(size: 12.5),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Sil',
                        onPressed: () => _delete(item),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: ScoutiqColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
