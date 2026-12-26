// Jetons et reprise des requêtes, contre un vrai serveur HTTP local.
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/core/next_route.dart';
import 'package:mutation/core/session.dart';
import 'package:mutation/features/progression/xp_gain.dart';

class _Server {
  _Server(this._http);
  final HttpServer _http;
  final calls = <String>[];
  String valid = 'neuf';
  int refreshStatus = 200;
  bool alwaysExpired = false;
  String get url => 'http://127.0.0.1:${_http.port}';

  static Future<_Server> start() async {
    final s = _Server(await HttpServer.bind('127.0.0.1', 0));
    s._http.listen(s._handle);
    addTearDown(() => s._http.close(force: true));
    return s;
  }

  Future<void> _handle(HttpRequest q) async {
    final auth = q.headers.value('authorization');
    calls.add('${q.method} ${q.uri.path} ${auth ?? '-'}');
    await q.drain<void>();
    void send(int status, Object body) {
      q.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(body))
        ..close();
    }

    if (q.uri.path == '/v1/auth/refresh') {
      return refreshStatus == 200
          ? send(200, {'accessToken': valid, 'refreshToken': 'r2'})
          : send(refreshStatus, {'code': 'REFRESH_TOKEN_REUSED', 'title': 'Refusé'});
    }
    if (alwaysExpired || (auth != null && auth != 'Bearer $valid')) return send(401, {'code': 'TOKEN_EXPIRED', 'title': 'Session expirée'});
    send(200, {'data': [], 'page': {'nextCursor': null}});
  }
}

Future<(Api, _Server, List<int>)> _setup() async {
  final s = await _Server.start();
  final lost = [0];
  final api = Api(baseUrl: s.url, store: TokenStore())
    ..accessToken = 'vieux'
    ..refreshToken = 'r1'
    ..onSessionLost = () => lost[0]++;
  return (api, s, lost);
}

void main() {
  test('Jeton expiré sur une route publique : un seul renouvellement partagé, puis reprise', () async {
    final (api, s, lost) = await _setup();
    await Future.wait([api.feed(), api.feed(), api.userOutfits('u')]);
    expect(s.calls.where((c) => c.contains('/auth/refresh')), ['POST /v1/auth/refresh -']);
    expect(s.calls.where((c) => c.endsWith('Bearer neuf')), hasLength(3));
    expect((api.accessToken, api.refreshToken, lost[0]), ('neuf', 'r2', 0));
  });

  test('Encore expiré après renouvellement : une seule reprise, pas de boucle', () async {
    final (api, s, _) = await _setup();
    s.alwaysExpired = true;
    await expectLater(api.feed(), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'TOKEN_EXPIRED')));
    expect(s.calls, hasLength(3));
  });

  test('Renouvellement refusé : session perdue une seule fois, jetons effacés, invité servi ensuite', () async {
    final (api, s, lost) = await _setup();
    s.refreshStatus = 401;
    final results = await Future.wait([for (var i = 0; i < 3; i++) api.feed().then<Object>((_) => 'ok', onError: (Object e) => e)]);
    expect(results.every((r) => r is ApiError), isTrue);
    expect((lost[0], api.accessToken, api.refreshToken), (1, null, null));
    await api.feed();
    expect(s.calls.last, 'GET /v1/feed -');
  });

  test('Renouvellement en panne : jetons gardés, erreur « serveur injoignable »', () async {
    final (api, s, lost) = await _setup();
    s.refreshStatus = 503;
    await expectLater(api.feed(), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'NETWORK')));
    expect((lost[0], api.accessToken, api.refreshToken), (0, 'vieux', 'r1'));
  });

  test('Jeton expiré sans moyen de le renouveler : redevient invité au lieu d\'échouer sans fin', () async {
    final (api, _, lost) = await _setup();
    api.refreshToken = null;
    await expectLater(api.feed(), throwsA(isA<ApiError>()));
    expect((lost[0], api.accessToken), (1, null));
    await api.feed();
  });

  test('201 ouvre la session, 202 demande le code : c\'est la réponse qui dit le mode du serveur', () async {
    final http = await HttpServer.bind('127.0.0.1', 0);
    addTearDown(() => http.close(force: true));
    final session = {'tokens': {'accessToken': 'a', 'refreshToken': 'r'}, 'me': {'user': {'id': 'u-neo', 'handle': 'neo', 'displayName': 'neo', 'level': 1, 'rank': 'rookie'}}};
    var confirm = false;
    final bodies = <String, Object?>{};
    http.listen((q) async {
      bodies[q.uri.path] = jsonDecode(await utf8.decodeStream(q));
      final wait = q.uri.path.endsWith('/resend') || (confirm && q.uri.path.endsWith('/register'));
      q.response..statusCode = wait ? 202 : 201..headers.contentType = ContentType.json..write(jsonEncode(wait ? {'confirmationRequired': true} : session));
      await q.response.close();
    });
    final api = Api(baseUrl: 'http://127.0.0.1:${http.port}', store: TokenStore());
    Future<Me?> register() => api.register(email: 'e@test.invalid', password: 'p', handle: 'neo', birthDate: '2003-04-12', universes: ['skate']);
    expect((await register())!.user.handle, 'neo');
    expect(api.accessToken, 'a');
    await api.clearTokens();
    confirm = true;
    expect(await register(), isNull);
    expect(api.accessToken, isNull);
    await api.resendSignupCode('e@test.invalid');
    expect((await api.confirmSignup('e@test.invalid', 'AB12-CD34', 'p')).user.handle, 'neo');
    expect(bodies['/v1/auth/register/confirm'], {'email': 'e@test.invalid', 'code': 'AB12-CD34', 'password': 'p'});
    expect(api.accessToken, 'a');
  });

  test('Relances : seulement si le serveur est injoignable, deux au plus', () {
    final net = ApiError(0, 'NETWORK', '');
    expect([networkRetry(0, net), networkRetry(1, net), networkRetry(2, net)], [isNotNull, isNotNull, isNull]);
    expect(networkRetry(0, ApiError(404, 'OUTFIT_NOT_FOUND', '')), isNull);
    expect(networkRetry(0, StateError('x')), isNull);
  });

  test('next : chemins internes connus seulement', () {
    for (final ok in ['/mutate/o1?dailyDropId=d&imposedId=g', '/user/u', '/drop', '/collections/c']) {
      expect(safeNext(ok), ok);
      expect(Uri.parse(authRoute('/login', ok)).queryParameters['next'], ok);
    }
    for (final bad in [null, '', 'mutate/o1', '//evil.test/mutate/1', 'https://evil.test/', r'/\evil.test', '/login', '/register?next=/drop', '/welcome', '/', '/mutate/../login', 'javascript:alert(1)']) {
      expect(safeNext(bad), isNull, reason: '$bad');
      expect(authRoute('/login', bad), '/login');
    }
  });

  test('Nœud d\'arbre : le statut seul verrouille ; une tenue non publique ne s\'exporte pas', () {
    LineageNode node(String status, String visibility) => LineageNode.fromJson({
          'id': 'n', 'generation': 0, 'status': status, 'visibility': visibility,
          'pieces': [{'garment': {'id': 'g', 'name': 'g', 'category': 'x', 'family': 'TOP'}}],
        });
    final mine = node('published', 'followers');
    expect((mine.visible, mine.exportable), (true, false));
    expect(node('published', 'public').exportable, isTrue);
    expect(node('locked', 'followers').visible, isFalse);
    expect((node('ghost', 'public').ghost, node('ghost', 'public').exportable), (true, false));
  });

  test('Gain d\'XP : écart lu sur le serveur, jamais bloquant', () async {
    final api = _ProgressApi();
    final (out, gain) = await withXpGain(api, () async { api.published = true; return 'tenue'; });
    expect((out, gain!.label), ('tenue', '+160 XP · NIVEAU 2 · BADGE PREMIER LOOK'));
    final (_, none) = await withXpGain(api, () async => 1);
    expect(none!.label, isNull);
    api.fail = true;
    expect(await withXpGain(api, () async => 2), (2, null));
    await expectLater(withXpGain<int>(api, () async => throw ApiError(422, 'X', 'refus')), throwsA(isA<ApiError>()));
  });
}

class _ProgressApi extends Api {
  _ProgressApi() : super(baseUrl: 'http://127.0.0.1:9', store: TokenStore());
  bool published = false, fail = false;
  @override
  Future<Map<String, dynamic>> progress() async => fail
      ? throw ApiError(0, 'NETWORK', '')
      : {'xp': published ? 160 : 0, 'level': published ? 2 : 1, 'badges': [if (published) {'slug': 'premier-look', 'label': 'Premier look'}]};
}
