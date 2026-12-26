// Réseau instable des parcours : un petit relais local entre l'application et la VRAIE API.
import 'dart:async';
import 'dart:io';

enum Net { up, slow, error500, down, lostReply }

/// Relais HTTP vers l'API. `down` coupe la connexion sans répondre, comme un serveur arrêté ;
/// `lostReply` laisse l'API traiter les écritures (hors GET), puis coupe avant la réponse, comme une perte de réseau en plein envoi.
class Relay {
  Relay(this._server, this._target);
  final HttpServer _server;
  final Uri _target;
  final _client = HttpClient();
  Net net = Net.up;
  final seen = <String>[]; // « MÉTHODE /chemin » transmis à l'API

  static Future<Relay> start(String target) async {
    final relay = Relay(await HttpServer.bind(InternetAddress.loopbackIPv4, 0), Uri.parse(target));
    relay._server.listen((r) => unawaited(relay._forward(r).catchError((Object _) {})));
    return relay;
  }

  String get url => 'http://127.0.0.1:${_server.port}';
  Future<void> stop() async {
    _client.close(force: true);
    await _server.close(force: true);
  }

  Future<void> _forward(HttpRequest q) async {
    if (net == Net.down) {
      (await q.response.detachSocket(writeHeaders: false)).destroy();
      return;
    }
    if (net == Net.error500) {
      q.response.statusCode = 500;
      q.response.headers.contentType = ContentType('application', 'problem+json');
      q.response.write('{"status":500,"code":"INTERNAL","title":"Erreur interne."}');
      await q.response.close();
      return;
    }
    if (net == Net.slow) await Future<void>.delayed(const Duration(milliseconds: 1200));
    seen.add('${q.method} ${q.uri.path}');
    final out = await _client.openUrl(q.method, _target.replace(path: q.uri.path, query: q.uri.hasQuery ? q.uri.query : null));
    out.followRedirects = false;
    q.headers.forEach((k, v) {
      if (!const {'host', 'connection', 'transfer-encoding', 'content-length', 'accept-encoding'}.contains(k)) out.headers.set(k, v);
    });
    if (q.contentLength >= 0) out.contentLength = q.contentLength;
    await out.addStream(q);
    final back = await out.close();
    if (net == Net.lostReply && q.method != 'GET') {
      await back.drain<void>();
      (await q.response.detachSocket(writeHeaders: false)).destroy();
      return;
    }
    q.response.statusCode = back.statusCode;
    back.headers.forEach((k, v) {
      if (!const {'connection', 'transfer-encoding', 'content-length', 'content-encoding'}.contains(k)) q.response.headers.set(k, v);
    });
    await q.response.addStream(back);
    await q.response.close();
  }
}
