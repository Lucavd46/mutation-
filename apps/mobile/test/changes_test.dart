// Lot 07 : « Depuis ta dernière visite », dans les alertes existantes.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/core/session.dart';
import 'package:mutation/features/social/social_screens.dart';
import 'package:mutation/app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'builder_screen_test.dart' show loadFonts;
import 'first_try_test.dart' show FirstTryApi, end, k, settle, tap;

Map<String, dynamic> _user(String h) => {'id': 'u-$h', 'handle': h, 'displayName': h, 'level': 1, 'rank': 'rookie'};
Map<String, dynamic> _outfit(String id, int gen, String who) => {
      'id': id, 'rootId': 'g0', 'generation': gen, 'author': _user(who), 'publishedAt': '2026-12-26T10:00:00Z', 'status': 'published',
      'items': [
        {'id': '$id-j', 'originItemId': 'piece', 'garment': {'id': 'jean', 'name': 'Jean baggy brut', 'category': 'x', 'family': 'BOTTOM', 'image': null}, 'isInherited': gen > 0},
        {'id': '$id-t', 'originItemId': '$id-t', 'garment': {'id': 'tee-$id', 'name': 'Tee', 'category': 'x', 'family': 'TOP', 'image': null}},
      ],
    };
Map<String, dynamic> _step(String id, int gen, String who) => {'outfitId': id, 'generation': gen, 'publishedAt': '2026-12-26T10:00:00Z', 'author': _user(who)};
Map<String, dynamic> _branch(List<(String, int, String)> steps, {bool stopped = false}) =>
    {'lastSeen': _outfit('g0', 0, 'sam'), 'latest': _outfit(steps.last.$1, steps.last.$2, steps.last.$3), 'stopped': stopped, 'steps': [for (final s in steps) _step(s.$1, s.$2, s.$3)]};
PieceChange _change(List<Map<String, dynamic>> branches, {List<String> alerts = const ['a1']}) =>
    PieceChange.fromJson({'originItemId': 'piece', 'garment': {'name': 'Jean baggy brut'}, 'count': 9, 'alertIds': alerts, 'branches': branches});

final _long = [('m1', 1, 'mia'), ('n2', 2, 'noa'), ('u3', 3, 'ugo')];
final _short = [('l1', 1, 'lou')];

class _Api extends FirstTryApi {
  List<PieceChange> cards = [];
  bool offline = false;
  int unread = 0;
  final seen = <String>[], piecesOpened = <String>[];
  ApiError get _net => ApiError(0, 'NETWORK', 'Serveur injoignable.');
  @override
  Future<(List<AppNotification>, String?)> notifications({String? cursor}) async => offline ? throw _net : ([
        AppNotification.fromJson({'id': 'a1', 'type': 'outfit_mutated', 'actors': [_user('lou')], 'createdAt': '2026-12-26T10:00:00Z', 'read': false}),
        AppNotification.fromJson({'id': 'a2', 'type': 'likes_grouped', 'actors': [_user('eden')], 'createdAt': '2026-12-26T10:00:00Z', 'read': false}),
      ], null);
  @override
  Future<List<PieceChange>> changes() async => offline ? throw _net : cards;
  @override
  Future<void> markSeen(List<String> ids) async { if (offline) throw _net; seen.addAll(ids); }
  @override
  Future<int> unreadCount() async => offline ? throw _net : unread;
  @override
  Future<PieceLife> piece(String id, {String? through, String? cursor, int limit = 30}) async { piecesOpened.add('$id $through'); throw offline ? _net : ApiError(404, 'PIECE_NOT_FOUND', 'Pièce introuvable'); }
}

Future<_Api> _boot(WidgetTester t, _Api api, {Size size = const Size(360, 640), double text = 1}) async {
  t.view.physicalSize = size; t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.view.reset); addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  api.login_('sam');
  await t.pumpWidget(ProviderScope(retry: networkRetry, overrides: [apiProvider.overrideWithValue(api)], child: const MutationApp()));
  await settle(t);
  await tap(t, 'nav.3');
  return api;
}

void main() {
  setUpAll(loadFonts);

  test('B-099 · une alerte de réaction ne nomme personne, même si un serveur ancien envoie un nom', () {
    AppNotification reaction(int n, [List<Object> actors = const []]) =>
        AppNotification.fromJson({'id': 'r', 'type': 'critique_received', 'groupCount': n, 'actors': actors, 'createdAt': '2026-12-27T10:00:00Z', 'read': false});
    expect(notificationText(reaction(1)), '1 personne a réagi à ta tenue');
    expect(notificationText(reaction(3, [_user('lou')])), '3 personnes ont réagi à ta tenue');
  });

  for (final (size, text) in [(const Size(360, 616), 1.0), (const Size(360, 640), 1.3), (const Size(411, 891), 1.0)]) {
    testWidgets('Deux branches : phrase prouvée, avant et maintenant, étapes, branche exacte · ${size.width}×${size.height} ×$text', (t) async {
      final handle = t.ensureSemantics();
      final api = await _boot(t, _Api()..cards = [_change([_branch(_long), _branch(_short, stopped: true)])], size: size, text: text);
      expect(find.text('Depuis ta dernière visite'), findsOneWidget);
      expect(find.text('Ta pièce « Jean baggy brut » a été reprise dans quatre styles.'), findsOneWidget);
      expect(find.text('+ 1 autre branche'), findsOneWidget);
      expect(find.textContaining('a muté ta tenue'), findsNothing); // déjà racontée par la carte
      expect(find.textContaining('a aimé ta tenue'), findsOneWidget);
      expect(api.seen, isEmpty, reason: 'rien n\'est vu avant d\'être déroulé');
      await tap(t, 'changes.piece.open');
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      await t.ensureVisible(k('changes.step.l1'));
      await settle(t);
      expect(find.textContaining('a gardé une autre pièce'), findsOneWidget);
      await tap(t, 'changes.step.l1');
      expect(api.piecesOpened.last, 'piece l1');
      handle.dispose();
      await end(t);
    });
  }

  testWidgets('Une seule reprise : jamais « deux styles », même si le serveur annonce plus', (t) async {
    await _boot(t, _Api()..cards = [_change([_branch(_short)])]);
    expect(find.text('Ta pièce « Jean baggy brut » a été reprise par @lou.'), findsOneWidget);
    expect(find.textContaining('Autre branche'), findsNothing);
    await end(t);
  });

  testWidgets('Point de lecture : seulement les étapes affichées à l\'écran ; la carte ne bouge pas pendant la lecture', (t) async {
    final many = [for (var i = 1; i <= 12; i++) ('s$i', i, 'p$i')];
    final api = await _boot(t, _Api()..cards = [_change([_branch(many), _branch(_short)])]);
    await tap(t, 'changes.piece.open');
    await settle(t);
    expect(api.seen, contains('s1'));
    expect(api.seen, isNot(contains('s12')));
    expect(api.seen, isNot(contains('l1')), reason: 'la branche sœur reste à voir');
    // Une étape arrive et le serveur ne renvoie plus que l'inédit : la lecture en cours reste en place.
    api.cards = [_change([_branch([('z13', 13, 'zoe')])])];
    ProviderScope.containerOf(t.element(find.byType(MutationApp))).read(unreadProvider.notifier).set(7);
    await settle(t);
    expect(k('changes.step.s1'), findsOneWidget);
    await tap(t, 'changes.piece.more');
    expect(k('changes.step.s1'), findsNothing);
    expect(k('changes.step.z13'), findsOneWidget);
    await settle(t);
    expect(api.seen, contains('z13'));
    await end(t);
  });

  testWidgets('Hors ligne : le point de lecture attend, l\'ancienne alerte ouverte ne montre rien ; au retour, le contenu masqué a disparu', (t) async {
    final api = await _boot(t, _Api()..cards = [_change([_branch(_long)])]);
    api.offline = true;
    await tap(t, 'changes.piece.open');
    await settle(t);
    expect(api.seen, isEmpty);
    await tap(t, 'changes.step.m1');
    await t.pump(const Duration(seconds: 3));
    await settle(t);
    expect(api.piecesOpened.last, 'piece m1');
    expect(find.textContaining('@mia'), findsNothing);
    api.offline = false;
    api.cards = [_change([_branch([('u3', 3, 'ugo')])])]; // mia et noa masquées entre-temps
    await t.binding.handlePopRoute();
    await settle(t);
    expect(find.textContaining('@mia'), findsNothing);
    expect(find.textContaining('@ugo'), findsWidgets);
    expect(api.seen, contains('m1'), reason: 'le point de lecture hors ligne est renvoyé');
    await end(t);
  });

  testWidgets('Personne bloquée depuis cet appareil, réseau coupé juste après : ni carte, ni ligne, ni nom (B-089)', (t) async {
    final api = await _boot(t, _Api()..cards = [_change([_branch(_short)])]);
    expect(find.textContaining('@eden'), findsOneWidget);
    api.offline = true;
    final blocked = ProviderScope.containerOf(t.element(find.byType(MutationApp))).read(blockedUserProvider.notifier);
    blocked.set('u-eden');
    await settle(t);
    expect(find.textContaining('@eden'), findsNothing);
    blocked.set('u-lou');
    await settle(t);
    expect(find.textContaining('@lou'), findsNothing);
    await end(t);
  });

  testWidgets('Quitter les alertes puis revenir : ce qui a été vu ne revient pas, une liste vide reste calme', (t) async {
    final api = await _boot(t, _Api()..cards = [_change([_branch(_short)])]);
    await tap(t, 'changes.piece.open');
    await settle(t);
    expect(api.seen, ['l1']);
    api.cards = [];
    await tap(t, 'nav.0');
    await tap(t, 'nav.3');
    expect(find.text('Depuis ta dernière visite'), findsNothing);
    await end(t);
  });
}
