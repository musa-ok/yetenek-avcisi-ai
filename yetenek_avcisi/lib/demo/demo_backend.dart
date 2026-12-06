import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// `--dart-define=DEMO_MODE=true` ile derlenen sürüm sunucuya hiç bağlanmaz:
/// bütün HTTP istekleri `assets/demo/demo_data.json` içindeki kayıtlı
/// yanıtlarla cevaplanır (bkz. scripts/build_demo_data.py).
const bool kDemoMode = bool.fromEnvironment('DEMO_MODE');

const String kDemoPlayerEmail = 'arda@example.com';
const String kDemoScoutEmail = 'scout@example.com';
const String kDemoPassword = 'sunum2026';

const _unavailable = 'Demo sürümünde bu işlem yapılamaz.';

/// Demo verisindeki `/static/demo/<dosya>` fotoğrafları uygulamaya gömülü:
/// ağa çıkmadan `assets/demo/<dosya>` olarak gösterilir. Demo dışında null.
String? demoAssetFor(String? url) {
  const prefix = '/static/demo/';
  if (!kDemoMode || url == null || !url.startsWith(prefix)) return null;
  return 'assets/demo/${url.substring(prefix.length)}';
}

class DemoBackend {
  DemoBackend._();

  static final Map<String, Map<String, dynamic>> _roles = {};
  static final Map<String, String> _tokenRoles = {};
  static Duration _shift = Duration.zero;
  static int _nextId = 9000;

  static Future<void> load() async {
    final raw = await rootBundle.loadString('assets/demo/demo_data.json');
    final data = json.decode(raw) as Map<String, dynamic>;
    final captured = DateTime.tryParse('${data['captured_at']}');
    if (captured != null) _shift = DateTime.now().toUtc().difference(captured.toUtc());
    final roles = data['roles'] as Map<String, dynamic>;
    roles.forEach((role, value) {
      final map = Map<String, dynamic>.from(value as Map);
      _roles[role] = map;
      final login = map['POST /auth/login'] as Map<String, dynamic>;
      _tokenRoles['${login['access_token']}'] = role;
      _tokenRoles['${login['refresh_token']}'] = role;
    });
  }

  static http.Client client() => MockClient(_handle);

  static String _roleOf(http.Request req) {
    final auth = req.headers['authorization'] ?? req.headers['Authorization'] ?? '';
    final token = auth.replaceFirst(RegExp('^Bearer ', caseSensitive: false), '').trim();
    return _tokenRoles[token] ?? 'player';
  }

  static Map<String, dynamic> _body(http.Request req) {
    if (req.body.isEmpty) return const {};
    try {
      final decoded = json.decode(req.body);
      return decoded is Map<String, dynamic> ? decoded : const {};
    } catch (_) {
      return Map<String, dynamic>.from(req.bodyFields);
    }
  }

  static Future<http.Response> _handle(http.Request req) async {
    // Gerçek ağ hissi için kısa gecikme.
    await Future<void>.delayed(const Duration(milliseconds: 180));
    try {
      final result = _route(req);
      if (kDebugMode) debugPrint('[demo] ${req.method} ${req.url.path} -> ${result.$1}');
      return _respond(result.$1, result.$2);
    } catch (e) {
      if (kDebugMode) debugPrint('[demo] ${req.method} ${req.url.path} -> HATA $e');
      return _respond(500, {'detail': 'Demo verisi okunamadı.'});
    }
  }

  static (int, Object?) _route(http.Request req) {
    final method = req.method.toUpperCase();
    final path = req.url.path;
    final q = req.url.queryParameters;

    // ── Oturum ──
    if (path.endsWith('/auth/login')) {
      final email = '${_body(req)['email'] ?? ''}'.toLowerCase();
      final role = email.contains('scout') ? 'scout' : 'player';
      return (200, _roles[role]!['POST /auth/login']);
    }
    if (path.endsWith('/auth/refresh')) {
      final token = '${_body(req)['refresh_token'] ?? ''}';
      return (200, _roles[_tokenRoles[token] ?? 'player']!['POST /auth/login']);
    }
    if (path.endsWith('/auth/logout') || path.endsWith('/notifications/register-device')) {
      return (200, <String, dynamic>{'ok': true});
    }
    if (path.startsWith('/auth/')) {
      return (400, {'detail': 'Demo sürümünde yeni hesap açılamaz; demo hesaplarla giriş yap.'});
    }

    final role = _roleOf(req);
    final data = _roles[role]!;

    if (method == 'GET') {
      if (path == '/players') return (200, _filterPlayers(data['GET /players'] as List, q));
      if (path == '/leaderboard') return (200, _filterLeaderboard(data['GET /leaderboard'] as Map, q, role));
      if (path == '/players/compare') {
        final hit = data['GET /players/compare?a=${q['a']}&b=${q['b']}'];
        return hit == null ? (404, {'detail': 'Oyuncu bulunamadı.'}) : (200, hit);
      }
      final legacy = RegExp(r'^/players/detail/(\d+)$').firstMatch(path);
      final key = legacy != null ? 'GET /players/${legacy.group(1)}' : 'GET $path';
      final hit = data[key];
      if (hit != null) return (200, hit);
      if (path == '/notifications') return (200, <Object>[]);
      if (path == '/players/multivideo/mine') return (200, {'total': 0, 'players': []});
      return (404, {'detail': _unavailable});
    }

    // ── Değişiklikler (yalnızca uygulama açıkken bellekte) ──
    if (method == 'POST' && path == '/contact-requests') return _sendContact(data, _body(req));
    final respond = RegExp(r'^/contact-requests/(\d+)/respond$').firstMatch(path);
    if (respond != null) return _respondContact(data, int.parse(respond.group(1)!), _body(req));
    if (path == '/saved-searches' && method == 'POST') return _saveSearch(data, _body(req));
    final delSearch = RegExp(r'^/saved-searches/(\d+)$').firstMatch(path);
    if (delSearch != null && method == 'DELETE') {
      final list = (data['GET /saved-searches'] as Map)['searches'] as List;
      list.removeWhere((s) => (s as Map)['id'] == int.parse(delSearch.group(1)!));
      return (204, null);
    }
    final read = RegExp(r'^/notifications/(\d+)/read$').firstMatch(path);
    if (read != null) {
      for (final n in (data['GET /notifications'] as List? ?? const [])) {
        if ((n as Map)['id'] == int.parse(read.group(1)!)) n['read'] = true;
      }
      return (200, {'ok': true});
    }
    if (path == '/me/multivideo-profile' && method == 'PATCH') return _updateProfile(data, _body(req));
    if (path == '/me' && method == 'PUT') return _updateMe(data, _body(req));
    if (path.startsWith('/shortlists/')) return (200, <String, dynamic>{'ok': true});
    if (path.contains('upload') || path.contains('finalize') || path.contains('create')) {
      return (400, {'detail': 'Demo sürümünde video yüklenip analiz edilemez.'});
    }
    return (400, {'detail': _unavailable});
  }

  static List _filterPlayers(List all, Map<String, String> q) {
    int? n(String k) => int.tryParse(q[k] ?? '');
    final position = q['position'];
    final city = (q['city'] ?? '').toLowerCase();
    return all.where((raw) {
      final p = raw as Map;
      final age = (p['age'] as num?)?.toInt() ?? 0;
      final ovr = (p['overall_rating'] as num?)?.toInt() ?? 0;
      if (position != null && position.isNotEmpty && p['position'] != position) return false;
      if (city.isNotEmpty && !'${p['city'] ?? ''}'.toLowerCase().contains(city)) return false;
      if (n('min_age') != null && age < n('min_age')!) return false;
      if (n('max_age') != null && age > n('max_age')!) return false;
      if (n('min_ovr') != null && ovr < n('min_ovr')!) return false;
      if (n('max_ovr') != null && ovr > n('max_ovr')!) return false;
      if (q['rising_7d'] == 'true' && p['rising_7d'] != true) return false;
      return true;
    }).toList();
  }

  static Map<String, dynamic> _filterLeaderboard(Map board, Map<String, String> q, String role) {
    const groups = {'U15': 15, 'U17': 17, 'U19': 19, 'U21': 21};
    final maxAge = groups[(q['age_group'] ?? '').toUpperCase()];
    final position = q['position'];
    var rank = 0;
    final entries = [
      for (final raw in board['entries'] as List)
        if ((maxAge == null || ((raw as Map)['age'] as num) <= maxAge) &&
            (position == null || position.isEmpty || (raw as Map)['position'] == position))
          {...(raw as Map), 'rank': ++rank},
    ];
    return {...board, 'entries': entries, 'total': entries.length};
  }

  static (int, Object?) _sendContact(Map<String, dynamic> data, Map<String, dynamic> body) {
    final playerId = (body['player_id'] as num?)?.toInt();
    Map? player;
    for (final p in data['GET /players'] as List) {
      if ((p as Map)['id'] == playerId) player = p;
    }
    if (player == null) return (404, {'detail': 'Oyuncu bulunamadı.'});
    final item = {
      'id': _nextId++,
      'status': 'pending',
      'message': body['message'],
      'player_id': playerId,
      'created_at': DateTime.now().toUtc().subtract(_shift).toIso8601String(),
      'responded_at': null,
      'player': {
        'user_id': player['user_id'],
        'name': player['name'],
        'age': player['age'],
        'profile_image_url': null,
        'phone_number': null,
      },
      'created': true,
    };
    player['contact_status'] = 'pending';
    final detail = data['GET /players/$playerId'];
    if (detail is Map) detail['contact_status'] = 'pending';
    final outgoing = data['GET /contact-requests/outgoing'];
    if (outgoing is Map) (outgoing['requests'] as List).insert(0, item);
    return (201, item);
  }

  static (int, Object?) _respondContact(Map<String, dynamic> data, int id, Map<String, dynamic> body) {
    final incoming = data['GET /contact-requests/incoming'];
    if (incoming is! Map) return (404, {'detail': 'İstek bulunamadı.'});
    for (final r in incoming['requests'] as List) {
      final req = r as Map;
      if (req['id'] != id) continue;
      final approve = body['approve'] == true;
      if (approve && req['requires_guardian'] == true && body['guardian_confirmed'] != true) {
        return (400, {'detail': '18 yaşından küçüksen velinin onayı gerekiyor.'});
      }
      req['status'] = approve ? 'approved' : 'declined';
      req['responded_at'] = DateTime.now().toUtc().subtract(_shift).toIso8601String();
      incoming['pending'] = ((incoming['pending'] as num? ?? 1) - 1).clamp(0, 99);
      return (200, req);
    }
    return (404, {'detail': 'İstek bulunamadı.'});
  }

  static (int, Object?) _saveSearch(Map<String, dynamic> data, Map<String, dynamic> body) {
    final holder = data.putIfAbsent('GET /saved-searches', () => {'searches': []}) as Map;
    final item = {
      'id': _nextId++,
      'name': body['name'],
      'filters': body['filters'] ?? {},
      'notify': true,
      'created_at': DateTime.now().toUtc().subtract(_shift).toIso8601String(),
    };
    (holder['searches'] as List).insert(0, item);
    return (201, item);
  }

  static (int, Object?) _updateMe(Map<String, dynamic> data, Map<String, dynamic> body) {
    final me = Map<String, dynamic>.from(data['GET /me'] as Map);
    for (final key in ['full_name', 'phone_number', 'birth_date', 'profile_image_url']) {
      if (body[key] != null) me[key] = body[key];
    }
    data['GET /me'] = me;
    final login = data['POST /auth/login'] as Map;
    login['user'] = {...(login['user'] as Map), ...me};
    _recomputeCompletion(data);
    return (200, me);
  }

  static (int, Object?) _updateProfile(Map<String, dynamic> data, Map<String, dynamic> body) {
    final profile = Map<String, dynamic>.from(data['GET /me/multivideo-profile'] as Map? ?? {});
    profile.addAll(body);
    data['GET /me/multivideo-profile'] = profile;
    _recomputeCompletion(data);
    return (200, profile);
  }

  /// Profil düzenlenince tamamlama yüzdesini sunucudaki kurallarla yeniden hesapla.
  static void _recomputeCompletion(Map<String, dynamic> data) {
    final completion = data['GET /me/profile-completion'];
    if (completion is! Map) return;
    final me = data['GET /me'] as Map? ?? const {};
    final profile = data['GET /me/multivideo-profile'] as Map? ?? const {};
    bool filled(Object? v) => v != null && '$v'.trim().isNotEmpty;
    final done = {
      'photo': filled(profile['profile_image_url']) || filled(me['profile_image_url']),
      'city': filled(profile['city']),
      'birth_date': filled(me['birth_date']),
      'phone': filled(me['phone_number']),
      'club': filled(profile['club_name']),
      'foot': filled(profile['preferred_foot']),
      'height': filled(profile['height_cm']),
      'weight': filled(profile['weight_kg']),
    };
    var percent = 0;
    Map? next;
    for (final raw in completion['items'] as List) {
      final item = raw as Map;
      if (done.containsKey(item['key'])) item['done'] = done[item['key']];
      if (item['done'] == true) {
        percent += (item['points'] as num).toInt();
      } else {
        next ??= item;
      }
    }
    completion['percent'] = percent;
    completion['next'] = next;
    completion['badge'] = percent >= 100;
    completion['headline'] = percent >= 100
        ? 'Profilin tam! Keşfet\'te “Profili tam” rozetiyle görünüyorsun.'
        : percent >= 75
            ? 'Az kaldı! Profilini tamamla, Keşfet\'te öne çık.'
            : 'Profilini doldurdukça scout\'lar seni daha kolay bulur.';
  }

  static final _isoDateTime = RegExp(
    r'\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:\d{2})?',
  );
  static final _isoDate = RegExp(r'"date":"(\d{4}-\d{2}-\d{2})"');

  /// Kayıtlı tarihleri bugüne kaydırır: "2 gün önce" hep 2 gün önce kalsın.
  static http.Response _respond(int status, Object? body) {
    if (body == null) return http.Response('', status);
    var text = json.encode(body);
    if (_shift.inMinutes.abs() > 1) {
      text = text.replaceAllMapped(_isoDateTime, (m) {
        final parsed = DateTime.tryParse(m[0]!);
        return parsed == null ? m[0]! : parsed.toUtc().add(_shift).toIso8601String();
      });
      final days = (_shift.inHours / 24).round();
      if (days != 0) {
        text = text.replaceAllMapped(_isoDate, (m) {
          final d = DateTime.parse(m[1]!).add(Duration(days: days));
          final s = '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
          return '"date":"$s"';
        });
      }
    }
    return http.Response.bytes(
      utf8.encode(text),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
}
