import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:yetenek_avcisi/app_services.dart';
import 'package:yetenek_avcisi/core/theme/scoutiq_theme.dart';
import 'package:yetenek_avcisi/services/engagement_api.dart';
import 'package:yetenek_avcisi/widgets/design/scoutiq_ui.dart';

/// İletişim isteği yalnızca scout hesaplarına açık; diğer rollerde düğme gösterilmez.
bool canRequestContact() =>
    (currentUserNotifier.value?.role ?? '').trim().toLowerCase() == 'scout';

/// Scout → oyuncu iletişimi.
///
/// Oyuncunun numarası scout'a ancak oyuncu (18 yaş altıysa velisiyle) isteği
/// onayladıktan sonra açılır. Onaylıysa doğrudan WhatsApp açılır.
Future<String?> startContactFlow(
  BuildContext context,
  PlayerListItem player,
) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (!canRequestContact()) {
    messenger?.showSnackBar(
      const SnackBar(
        content: Text(
          'Oyuncularla yalnızca onaylı scout hesapları iletişime geçebilir.',
        ),
      ),
    );
    return null;
  }

  switch (player.contactStatus) {
    case 'approved':
      final phone = player.phoneNumber?.trim() ?? '';
      if (phone.isEmpty) {
        messenger?.showSnackBar(
          const SnackBar(
            content: Text('Oyuncu profilinde telefon numarası yok.'),
          ),
        );
        return 'approved';
      }
      try {
        await openWhatsAppConversation(
          phoneRaw: phone,
          prefilledMessage:
              'Merhaba ${player.name}, Yetenek Avcısı üzerinden profilini inceledim.',
        );
      } catch (_) {
        messenger?.showSnackBar(
          const SnackBar(content: Text('WhatsApp açılamadı.')),
        );
      }
      return 'approved';
    case 'pending':
      messenger?.showSnackBar(
        const SnackBar(content: Text('İsteğin oyuncunun onayını bekliyor.')),
      );
      return 'pending';
    case 'declined':
      messenger?.showSnackBar(
        const SnackBar(
          content: Text(
            'Oyuncu şu an iletişim bilgilerini paylaşmak istemiyor.',
          ),
        ),
      );
      return 'declined';
  }

  final sent = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ContactRequestSheet(player: player),
  );
  if (sent != null) {
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          sent == 'pending'
              ? 'İstek gönderildi. ${player.name} onaylayınca numarası açılacak.'
              : 'Bu oyuncuya daha önce istek gönderdin.',
        ),
      ),
    );
  }
  return sent;
}

/// Oyuncu kartlarındaki iletişim düğmesinin metni ve ikonu.
({String label, IconData icon, bool muted}) contactActionFor(
  PlayerListItem player,
) {
  switch (player.contactStatus) {
    case 'approved':
      return (
        label: 'WhatsApp\'tan yaz',
        icon: Icons.chat_rounded,
        muted: false,
      );
    case 'pending':
      return (
        label: 'Onay bekleniyor',
        icon: Icons.schedule_rounded,
        muted: true,
      );
    case 'declined':
      return (
        label: 'İstek kabul edilmedi',
        icon: Icons.block_rounded,
        muted: true,
      );
    default:
      return (
        label: 'İletişim iste',
        icon: Icons.mark_email_unread_outlined,
        muted: false,
      );
  }
}

class _ContactRequestSheet extends StatefulWidget {
  const _ContactRequestSheet({required this.player});

  final PlayerListItem player;

  @override
  State<_ContactRequestSheet> createState() => _ContactRequestSheetState();
}

class _ContactRequestSheetState extends State<_ContactRequestSheet> {
  final _message = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final result = await EngagementApi.sendContactRequest(
        playerId: widget.player.id,
        message: _message.text,
      );
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      Navigator.of(context).pop(result.created ? 'pending' : result.status);
    } on ApiException catch (e) {
      setState(() {
        _error = e.message;
        _sending = false;
      });
    } catch (_) {
      setState(() {
        _error = 'İstek gönderilemedi. Bağlantını kontrol et.';
        _sending = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.player;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ScoutiqAvatar(
                name: p.name,
                imageUrl: p.profileImageUrl,
                size: 48,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('İletişim isteği', style: ScoutiqText.body(size: 13)),
                    const SizedBox(height: 2),
                    Text(
                      p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ScoutiqText.title(
                        size: 19,
                        weight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const _InfoLine(
            icon: Icons.lock_outline_rounded,
            text: 'Oyuncunun numarası, isteğini onaylayana kadar gizli kalır.',
          ),
          const _InfoLine(
            icon: Icons.family_restroom_rounded,
            text:
                '18 yaşından küçük oyuncular velilerinin onayıyla yanıt verir.',
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _message,
            maxLength: 300,
            minLines: 3,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            style: ScoutiqText.body(size: 15, color: ScoutiqColors.textPrimary),
            decoration: const InputDecoration(
              hintText: 'Kendini ve kulübünü kısaca tanıt (isteğe bağlı)',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 4),
            Text(
              _error!,
              style: ScoutiqText.body(size: 13, color: ScoutiqColors.error),
            ),
          ],
          const SizedBox(height: 12),
          ScoutiqPrimaryButton(
            label: 'İsteği gönder',
            icon: Icons.send_rounded,
            loading: _sending,
            onTap: _send,
          ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: ScoutiqColors.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: ScoutiqText.body(size: 13.5))),
        ],
      ),
    );
  }
}

/// Oyuncu için gelen, scout için gönderilen istekler.
class ContactRequestsScreen extends StatefulWidget {
  const ContactRequestsScreen({super.key, required this.incoming});

  /// true: oyuncuya gelen istekler; false: scout'un gönderdikleri.
  final bool incoming;

  @override
  State<ContactRequestsScreen> createState() => _ContactRequestsScreenState();
}

class _ContactRequestsScreenState extends State<ContactRequestsScreen> {
  late Future<List<ContactRequestItem>> _future = _load();
  final Set<int> _busy = {};

  Future<List<ContactRequestItem>> _load() async {
    if (widget.incoming) {
      return (await EngagementApi.incomingContactRequests()).requests;
    }
    return EngagementApi.outgoingContactRequests();
  }

  Future<void> _reload() async {
    final next = _load();
    setState(() {
      _future = next;
    });
    await next;
  }

  Future<void> _respond(ContactRequestItem req, {required bool approve}) async {
    var guardian = false;
    if (approve && req.requiresGuardian) {
      final ok = await showModalBottomSheet<bool>(
        context: context,
        showDragHandle: true,
        builder: (_) => _GuardianConsentSheet(scoutName: req.counterpartName),
      );
      if (ok != true) return;
      guardian = true;
    }
    setState(() => _busy.add(req.id));
    final messenger = ScaffoldMessenger.of(context);
    try {
      await EngagementApi.respondContactRequest(
        requestId: req.id,
        approve: approve,
        guardianConfirmed: guardian,
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            approve
                ? '${req.counterpartName} artık seninle iletişime geçebilir.'
                : 'İstek reddedildi.',
          ),
        ),
      );
      await _reload();
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Yanıt gönderilemedi.')),
      );
    } finally {
      if (mounted) setState(() => _busy.remove(req.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Text(
          widget.incoming ? 'İletişim istekleri' : 'İletişim isteklerim',
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: FutureBuilder<List<ContactRequestItem>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting &&
                !snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return ListView(
                children: [
                  const SizedBox(height: 120),
                  ScoutiqEmptyState(
                    icon: Icons.wifi_off_rounded,
                    title: 'İstekler yüklenemedi',
                    actionLabel: 'Tekrar dene',
                    onAction: _reload,
                  ),
                ],
              );
            }
            final items = snap.data ?? const [];
            if (items.isEmpty) {
              return ListView(
                children: [
                  const SizedBox(height: 120),
                  ScoutiqEmptyState(
                    icon: Icons.mark_email_unread_outlined,
                    title: widget.incoming
                        ? 'Henüz istek yok'
                        : 'Henüz istek göndermedin',
                    message: widget.incoming
                        ? 'Bir scout seninle iletişime geçmek istediğinde burada onay vereceksin. Numaran onaylayana kadar gizli kalır.'
                        : 'Keşfet\'te bir oyuncuya "İletişim iste" dediğinde istekler burada listelenir.',
                  ),
                ],
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, i) => _ContactRequestCard(
                item: items[i],
                incoming: widget.incoming,
                busy: _busy.contains(items[i].id),
                onApprove: () => _respond(items[i], approve: true),
                onDecline: () => _respond(items[i], approve: false),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ContactRequestCard extends StatelessWidget {
  const _ContactRequestCard({
    required this.item,
    required this.incoming,
    required this.busy,
    required this.onApprove,
    required this.onDecline,
  });

  final ContactRequestItem item;
  final bool incoming;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onDecline;

  static String _ago(DateTime? at) {
    if (at == null) return '';
    final d = DateTime.now().difference(at.toLocal());
    if (d.inMinutes < 1) return 'şimdi';
    if (d.inHours < 1) return '${d.inMinutes} dk önce';
    if (d.inDays < 1) return '${d.inHours} sa önce';
    if (d.inDays < 7) return '${d.inDays} gün önce';
    return '${at.day.toString().padLeft(2, '0')}.${at.month.toString().padLeft(2, '0')}.${at.year}';
  }

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (item.status) {
      'approved' => (ScoutiqColors.primary, 'Onaylandı'),
      'declined' => (ScoutiqColors.textMuted, 'Reddedildi'),
      _ => (ScoutiqColors.warning, 'Bekliyor'),
    };
    final subtitle = [
      if (incoming) 'Scout',
      if (!incoming && item.counterpartAge != null)
        '${item.counterpartAge} yaş',
      if (item.counterpartCity != null && item.counterpartCity!.isNotEmpty)
        item.counterpartCity!,
      _ago(item.createdAt),
    ].where((e) => e.isNotEmpty).join(' · ');

    return ScoutiqCard(
      radius: 20,
      padding: const EdgeInsets.all(16),
      borderColor: item.isPending && incoming
          ? ScoutiqColors.warning.withValues(alpha: 0.35)
          : ScoutiqColors.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ScoutiqAvatar(
                name: item.counterpartName,
                imageUrl: item.counterpartImageUrl,
                size: 44,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.counterpartName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ScoutiqText.title(size: 15.5),
                    ),
                    const SizedBox(height: 2),
                    Text(subtitle, style: ScoutiqText.body(size: 12.5)),
                  ],
                ),
              ),
              ScoutiqTag(label: label, color: color, dense: true),
            ],
          ),
          if (item.message != null && item.message!.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: ScoutiqColors.border),
              ),
              child: Text(
                '“${item.message!.trim()}”',
                style: ScoutiqText.body(
                  size: 14,
                  color: ScoutiqColors.textPrimary,
                ),
              ),
            ),
          ],
          if (incoming && item.isPending) ...[
            const SizedBox(height: 14),
            if (item.requiresGuardian)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    const Icon(
                      Icons.family_restroom_rounded,
                      size: 16,
                      color: ScoutiqColors.warning,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Onaylamadan önce velinle birlikte değerlendir.',
                        style: ScoutiqText.body(
                          size: 12.5,
                          color: ScoutiqColors.warning,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: ScoutiqGhostButton(
                    expanded: true,
                    label: 'Reddet',
                    onTap: busy ? null : onDecline,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ScoutiqPrimaryButton(
                    height: 52,
                    label: 'Onayla',
                    loading: busy,
                    onTap: onApprove,
                  ),
                ),
              ],
            ),
          ],
          if (!incoming &&
              item.isApproved &&
              (item.phoneNumber ?? '').isNotEmpty) ...[
            const SizedBox(height: 14),
            ScoutiqPrimaryButton(
              height: 50,
              label: 'WhatsApp\'tan yaz',
              icon: Icons.chat_rounded,
              onTap: () => openWhatsAppConversation(
                phoneRaw: item.phoneNumber!,
                prefilledMessage:
                    'Merhaba ${item.counterpartName}, Yetenek Avcısı üzerinden yazıyorum.',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _GuardianConsentSheet extends StatefulWidget {
  const _GuardianConsentSheet({required this.scoutName});

  final String scoutName;

  @override
  State<_GuardianConsentSheet> createState() => _GuardianConsentSheetState();
}

class _GuardianConsentSheetState extends State<_GuardianConsentSheet> {
  bool _confirmed = false;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(
              Icons.family_restroom_rounded,
              size: 36,
              color: ScoutiqColors.primary,
            ),
            const SizedBox(height: 12),
            Text(
              'Veli onayı',
              textAlign: TextAlign.center,
              style: ScoutiqText.title(size: 20, weight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'Onaylarsan ${widget.scoutName} telefon numaranı görecek ve sana WhatsApp\'tan yazabilecek. '
              '18 yaşından küçük olduğun için bu kararı velinle birlikte vermelisin.',
              textAlign: TextAlign.center,
              style: ScoutiqText.body(size: 14),
            ),
            const SizedBox(height: 16),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(() => _confirmed = !_confirmed),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Checkbox(
                      value: _confirmed,
                      onChanged: (v) => setState(() => _confirmed = v ?? false),
                    ),
                    Expanded(
                      child: Text(
                        'Velim bu isteği gördü ve numaramın paylaşılmasını onaylıyor.',
                        style: ScoutiqText.body(
                          size: 14,
                          color: ScoutiqColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            ScoutiqPrimaryButton(
              label: 'Onayla ve paylaş',
              onTap: _confirmed ? () => Navigator.of(context).pop(true) : null,
            ),
          ],
        ),
      ),
    );
  }
}
