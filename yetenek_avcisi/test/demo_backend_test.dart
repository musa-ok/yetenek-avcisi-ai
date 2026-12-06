import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:yetenek_avcisi/demo/demo_backend.dart';

final _base = Uri.parse('https://demo.invalid');

Future<(http.Client, String)> _login(String email) async {
  final client = DemoBackend.client();
  final res = await client.post(
    _base.resolve('/auth/login'),
    body: json.encode({'email': email, 'password': kDemoPassword}),
    headers: {'Content-Type': 'application/json'},
  );
  expect(res.statusCode, 200);
  return (client, '${json.decode(res.body)['access_token']}');
}

Future<http.Response> _get(http.Client c, String token, String path) => c.get(
      _base.resolve(path),
      headers: {'Authorization': 'Bearer $token'},
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(DemoBackend.load);

  test('player demo answers the screens it needs', () async {
    final (c, token) = await _login(kDemoPlayerEmail);
    for (final path in [
      '/me',
      '/players',
      '/players/multivideo/mine',
      '/contact-requests/incoming',
      '/me/profile-completion',
      '/me/profile-views',
      '/notifications',
      '/leaderboard',
    ]) {
      expect((await _get(c, token, path)).statusCode, 200, reason: path);
    }
    final me = json.decode((await _get(c, token, '/me')).body);
    expect(me['role'], 'Futbolcu');
  });

  test('scout demo answers scout screens and hides phones', () async {
    final (c, token) = await _login(kDemoScoutEmail);
    for (final path in [
      '/contact-requests/outgoing',
      '/saved-searches',
      '/shortlists/mine',
      '/players/multivideo/mine',
    ]) {
      expect((await _get(c, token, path)).statusCode, 200, reason: path);
    }
    final players = json.decode((await _get(c, token, '/players')).body) as List;
    for (final p in players) {
      if (p['contact_status'] != 'approved') expect(p['phone_number'], isNull);
    }
  });

  test('filters, leaderboard groups and writes work in memory', () async {
    final (c, token) = await _login(kDemoScoutEmail);
    final keepers = json.decode(
      (await _get(c, token, '/players?position=Kaleci')).body,
    ) as List;
    expect(keepers, isNotEmpty);
    expect(keepers.every((p) => p['position'] == 'Kaleci'), isTrue);

    final u17 = json.decode((await _get(c, token, '/leaderboard?age_group=U17')).body);
    final entries = u17['entries'] as List;
    expect(entries.every((e) => (e['age'] as num) <= 17), isTrue);
    expect(entries.first['rank'], 1);

    final target = (json.decode((await _get(c, token, '/players')).body) as List)
        .firstWhere((p) => p['contact_status'] == 'none');
    final sent = await c.post(
      _base.resolve('/contact-requests'),
      headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
      body: json.encode({'player_id': target['id']}),
    );
    expect(sent.statusCode, 201);
    final again = json.decode((await _get(c, token, '/players/${target['id']}')).body);
    expect(again['contact_status'], 'pending');

    final upload = await c.post(
      _base.resolve('/players/multivideo/create-highlight'),
      headers: {'Authorization': 'Bearer $token'},
    );
    expect(upload.statusCode, 400);
    expect(json.decode(upload.body)['detail'], contains('Demo'));
  });
}
