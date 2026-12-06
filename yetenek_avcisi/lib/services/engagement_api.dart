import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:yetenek_avcisi/app_services.dart';
import 'package:yetenek_avcisi/core/api/api_client.dart';

/// İletişim isteği, profil görüntülenme, kayıtlı arama ve sıralama uçları.
class EngagementApi {
  EngagementApi._();

  static Map<String, dynamic> _decode(http.Response res, {int ok = 200}) {
    if (res.statusCode != ok && res.statusCode != 200) {
      throw ApiException(_detail(res), res.statusCode);
    }
    if (res.body.isEmpty) return const {};
    final decoded = json.decode(res.body);
    return decoded is Map<String, dynamic> ? decoded : const {};
  }

  static String _detail(http.Response res) {
    try {
      final decoded = json.decode(res.body);
      if (decoded is Map && decoded['detail'] is String) {
        return (decoded['detail'] as String).trim();
      }
    } catch (_) {}
    return 'Sunucu hatası (${res.statusCode}).';
  }

  // ── İletişim isteği ──

  static Future<ContactRequestItem> sendContactRequest({
    required int playerId,
    String? message,
  }) async {
    final res = await ApiClient.post(
      '/contact-requests',
      body: {
        'player_id': playerId,
        if (message != null && message.trim().isNotEmpty) 'message': message.trim(),
      },
      authRequired: true,
    );
    return ContactRequestItem.fromJson(_decode(res, ok: 201));
  }

  static Future<({List<ContactRequestItem> requests, int pending})>
      incomingContactRequests() async {
    final data = _decode(
      await ApiClient.get('/contact-requests/incoming', authRequired: true),
    );
    return (
      requests: ContactRequestItem.listFrom(data['requests']),
      pending: (data['pending'] as num?)?.toInt() ?? 0,
    );
  }

  static Future<List<ContactRequestItem>> outgoingContactRequests() async {
    final data = _decode(
      await ApiClient.get('/contact-requests/outgoing', authRequired: true),
    );
    return ContactRequestItem.listFrom(data['requests']);
  }

  static Future<ContactRequestItem> respondContactRequest({
    required int requestId,
    required bool approve,
    bool guardianConfirmed = false,
  }) async {
    final res = await ApiClient.post(
      '/contact-requests/$requestId/respond',
      body: {'approve': approve, 'guardian_confirmed': guardianConfirmed},
      authRequired: true,
    );
    return ContactRequestItem.fromJson(_decode(res));
  }

  // ── Profil görüntülenme ──

  static Future<ProfileViewsSummary> profileViews({int days = 7}) async {
    final data = _decode(
      await ApiClient.get(
        '/me/profile-views',
        query: {'days': '$days'},
        authRequired: true,
      ),
    );
    return ProfileViewsSummary.fromJson(data);
  }

  // ── Profil tamamlama ──

  static Future<ProfileCompletion> profileCompletion() async {
    final data = _decode(
      await ApiClient.get('/me/profile-completion', authRequired: true),
    );
    return ProfileCompletion.fromJson(data);
  }

  // ── Kayıtlı arama ──

  static Future<List<SavedSearchItem>> savedSearches() async {
    final data = _decode(await ApiClient.get('/saved-searches', authRequired: true));
    final raw = data['searches'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(SavedSearchItem.fromJson)
        .toList();
  }

  static Future<SavedSearchItem> createSavedSearch({
    required String name,
    required Map<String, dynamic> filters,
  }) async {
    final res = await ApiClient.post(
      '/saved-searches',
      body: {'name': name, 'filters': filters, 'notify': true},
      authRequired: true,
    );
    return SavedSearchItem.fromJson(_decode(res, ok: 201));
  }

  static Future<void> deleteSavedSearch(int id) async {
    final res = await ApiClient.delete('/saved-searches/$id');
    if (res.statusCode != 204 && res.statusCode != 200) {
      throw ApiException(_detail(res), res.statusCode);
    }
  }

  // ── Sıralama ──

  static Future<Leaderboard> leaderboard({
    String? ageGroup,
    String? position,
    String? city,
    int limit = 10,
  }) async {
    final data = _decode(
      await ApiClient.get(
        '/leaderboard',
        query: {
          if (ageGroup != null) 'age_group': ageGroup,
          if (position != null && position != 'Tum') 'position': position,
          if (city != null && city.trim().isNotEmpty) 'city': city.trim(),
          'limit': '$limit',
        },
        authRequired: true,
      ),
    );
    return Leaderboard.fromJson(data);
  }
}

class ContactRequestItem {
  const ContactRequestItem({
    required this.id,
    required this.status,
    this.message,
    this.playerId,
    this.createdAt,
    this.counterpartName = '',
    this.counterpartImageUrl,
    this.counterpartCity,
    this.counterpartAge,
    this.phoneNumber,
    this.requiresGuardian = false,
    this.created = true,
  });

  final int id;

  /// pending | approved | declined
  final String status;
  final String? message;
  final int? playerId;
  final DateTime? createdAt;

  /// Oyuncu için isteği gönderen scout, scout için oyuncu.
  final String counterpartName;
  final String? counterpartImageUrl;
  final String? counterpartCity;
  final int? counterpartAge;

  /// Yalnızca onaylanmış isteklerde (scout tarafı) dolu.
  final String? phoneNumber;
  final bool requiresGuardian;

  /// Gönderimde: yeni mi oluşturuldu, yoksa zaten var mıydı.
  final bool created;

  bool get isPending => status == 'pending';
  bool get isApproved => status == 'approved';
  bool get isDeclined => status == 'declined';

  static List<ContactRequestItem> listFrom(Object? raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(ContactRequestItem.fromJson)
        .toList();
  }

  factory ContactRequestItem.fromJson(Map<String, dynamic> m) {
    final scout = m['scout'];
    final player = m['player'];
    final other = scout is Map ? scout : (player is Map ? player : const {});
    return ContactRequestItem(
      id: (m['id'] as num?)?.toInt() ?? 0,
      status: '${m['status'] ?? 'pending'}',
      message: m['message']?.toString(),
      playerId: (m['player_id'] as num?)?.toInt(),
      createdAt: DateTime.tryParse('${m['created_at'] ?? ''}'),
      counterpartName: '${other['name'] ?? ''}',
      counterpartImageUrl: other['profile_image_url']?.toString(),
      counterpartCity: other['city']?.toString(),
      counterpartAge: (other['age'] as num?)?.toInt(),
      phoneNumber: other['phone_number']?.toString(),
      requiresGuardian: m['requires_guardian'] == true,
      created: m['created'] != false,
    );
  }
}

class ProfileViewsSummary {
  const ProfileViewsSummary({
    required this.uniqueScouts,
    required this.allTimeUniqueScouts,
    required this.daily,
  });

  final int uniqueScouts;
  final int allTimeUniqueScouts;

  /// Eskiden yeniye günlük benzersiz scout sayısı.
  final List<int> daily;

  factory ProfileViewsSummary.fromJson(Map<String, dynamic> m) {
    final raw = m['daily'];
    return ProfileViewsSummary(
      uniqueScouts: (m['unique_scouts'] as num?)?.toInt() ?? 0,
      allTimeUniqueScouts: (m['all_time_unique_scouts'] as num?)?.toInt() ?? 0,
      daily: raw is List
          ? raw
              .whereType<Map>()
              .map((d) => (d['count'] as num?)?.toInt() ?? 0)
              .toList()
          : const [],
    );
  }
}

class SavedSearchItem {
  const SavedSearchItem({
    required this.id,
    required this.name,
    required this.filters,
  });

  final int id;
  final String name;
  final Map<String, dynamic> filters;

  String? get position => filters['position'] as String?;
  String? get city => filters['city'] as String?;
  int? get minAge => (filters['min_age'] as num?)?.toInt();
  int? get maxAge => (filters['max_age'] as num?)?.toInt();
  int? get minOvr => (filters['min_ovr'] as num?)?.toInt();
  int? get maxOvr => (filters['max_ovr'] as num?)?.toInt();

  /// "Forvet · 14–17 yaş · OVR 75+ · İzmir"
  String get summary {
    final parts = <String>[
      position ?? 'Tüm mevkiler',
      if (minAge != null || maxAge != null)
        '${minAge ?? 14}–${maxAge ?? 40} yaş',
      if (minOvr != null && maxOvr != null)
        'OVR $minOvr–$maxOvr'
      else if (minOvr != null)
        'OVR $minOvr+'
      else if (maxOvr != null)
        'OVR ≤$maxOvr',
      if (city != null) city!,
    ];
    return parts.join(' · ');
  }

  factory SavedSearchItem.fromJson(Map<String, dynamic> m) {
    final f = m['filters'];
    return SavedSearchItem(
      id: (m['id'] as num?)?.toInt() ?? 0,
      name: '${m['name'] ?? ''}',
      filters: f is Map ? Map<String, dynamic>.from(f) : const {},
    );
  }
}

class LeaderboardEntry {
  const LeaderboardEntry({
    required this.rank,
    required this.playerId,
    required this.name,
    required this.age,
    required this.position,
    required this.overallRating,
    this.city,
    this.profileImageUrl,
    this.rising = false,
    this.isMe = false,
  });

  final int rank;
  final int playerId;
  final String name;
  final int age;
  final String position;
  final int overallRating;
  final String? city;
  final String? profileImageUrl;
  final bool rising;
  final bool isMe;

  factory LeaderboardEntry.fromJson(Map<String, dynamic> m) => LeaderboardEntry(
        rank: (m['rank'] as num?)?.toInt() ?? 0,
        playerId: (m['id'] as num?)?.toInt() ?? 0,
        name: '${m['name'] ?? ''}',
        age: (m['age'] as num?)?.toInt() ?? 0,
        position: '${m['position'] ?? ''}',
        overallRating: (m['overall_rating'] as num?)?.toInt() ?? 0,
        city: m['city']?.toString(),
        profileImageUrl: m['profile_image_url']?.toString(),
        rising: m['rising_7d'] == true,
        isMe: m['is_me'] == true,
      );
}

class Leaderboard {
  const Leaderboard({required this.entries, required this.total});

  final List<LeaderboardEntry> entries;
  final int total;

  factory Leaderboard.fromJson(Map<String, dynamic> m) {
    final raw = m['entries'];
    return Leaderboard(
      total: (m['total'] as num?)?.toInt() ?? 0,
      entries: raw is List
          ? raw
              .whereType<Map<String, dynamic>>()
              .map(LeaderboardEntry.fromJson)
              .toList()
          : const [],
    );
  }
}

class ProfileCompletionItem {
  const ProfileCompletionItem({
    required this.key,
    required this.label,
    required this.points,
    required this.hint,
    required this.done,
  });

  final String key;
  final String label;
  final int points;
  final String hint;
  final bool done;

  factory ProfileCompletionItem.fromJson(Map<String, dynamic> m) =>
      ProfileCompletionItem(
        key: '${m['key'] ?? ''}',
        label: '${m['label'] ?? ''}',
        points: (m['points'] as num?)?.toInt() ?? 0,
        hint: '${m['hint'] ?? ''}',
        done: m['done'] == true,
      );
}

class ProfileCompletion {
  const ProfileCompletion({
    required this.percent,
    required this.headline,
    required this.badge,
    required this.items,
    this.next,
  });

  final int percent;
  final String headline;

  /// %100 — Keşfet'te "Profili tam" rozeti.
  final bool badge;
  final List<ProfileCompletionItem> items;
  final ProfileCompletionItem? next;

  bool get isComplete => percent >= 100;
  List<ProfileCompletionItem> get missing => items.where((i) => !i.done).toList();

  factory ProfileCompletion.fromJson(Map<String, dynamic> m) {
    final raw = m['items'];
    final next = m['next'];
    return ProfileCompletion(
      percent: ((m['percent'] as num?)?.toInt() ?? 0).clamp(0, 100),
      headline: '${m['headline'] ?? ''}',
      badge: m['badge'] == true,
      items: raw is List
          ? raw
              .whereType<Map<String, dynamic>>()
              .map(ProfileCompletionItem.fromJson)
              .toList()
          : const [],
      next: next is Map<String, dynamic> ? ProfileCompletionItem.fromJson(next) : null,
    );
  }
}
