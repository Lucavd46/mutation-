import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/core/session.dart';
import 'package:mutation/core/theme.dart';
import 'package:mutation/features/builder/builder_screen.dart';
import 'package:mutation/features/drop/drop_screen.dart';
import 'package:mutation/features/progression/progress_screen.dart';
import 'builder_screen_test.dart' show loadFonts;

const _garment = {
  'id': 'tee',
  'name': 'Tee noir',
  'category': 'T_SHIRT',
  'family': 'TOP',
};
const _root = <String, dynamic>{
  'id': 'root',
  'rootId': 'root',
  'publishedAt': '2026-03-29T17:00:00Z',
  'items': [
    {'garment': _garment},
  ],
};

class _Api extends Api {
  _Api() : super(baseUrl: 'http://127.0.0.1:9', store: TokenStore());
  String? entry, reason;
  bool missing = false;
  @override
  Future<Map<String, dynamic>> currentDrop() async {
    if (missing) throw ApiError(404, 'DAILY_DROP_NOT_FOUND', 'Absent');
    return {
      'id': 'drop',
      'date': '2026-03-29',
      'status': 'live',
      'serverNow': '2026-03-29T19:00:00Z',
      'endsAt': '2026-03-30T17:00:00Z',
      'rootOutfit': {..._root, 'viewer': {'cannotMutateReason': reason}},
      'imposedGarment': _garment,
      'participantsCount': 3,
      'myParticipationOutfitId': entry,
    };
  }

  @override
  Future<Map<String, dynamic>> pastDrops({String? cursor, int? limit}) async => {'data': [], 'page': {'nextCursor': null}};
  @override
  Future<Outfit> outfit(String id) async => Outfit.fromJson(_root);
  @override
  Future<List<Garment>> catalog() async => [Garment.fromJson(_garment)];
  @override
  Future<Map<String, dynamic>> progress() async => {
    'level': 2,
    'rank': 'Rookie',
    'xp': 150,
    'xpForNextLevel': 400,
    'xpToday': 50,
    'xpDailyCap': 400,
    'returnBonusRemaining': 0,
    'missions': [
      {
        'label': 'Publier un look',
        'progress': 1,
        'target': 1,
        'xpReward': 30,
        'status': 'completed',
        'expiresAt': '2026-04-01T17:00:00Z',
      },
    ],
    'badges': [
      {'label': 'Premier look', 'earnedAt': '2026-03-29T19:00:00Z'},
    ],
  };
}

Future<void> _pump(WidgetTester t, Widget screen, _Api api) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.625;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ProviderScope(
      overrides: [apiProvider.overrideWithValue(api)],
      child: MaterialApp(theme: buildTheme(), home: screen),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);

  test(
    'Le serveur fixe l’heure de fin et la pièce transmise au builder',
    () async {
      final data = await _Api().currentDrop();
      final d = DailyDrop.fromJson(data);
      expect(d.duration, const Duration(hours: 22));
      expect(d.live, isTrue);
      expect(Uri.parse(d.builderRoute).path, '/mutate/root');
      expect(Uri.parse(d.builderRoute).queryParameters, {
        'imposedId': 'tee',
        'dailyDropId': 'drop',
      });
      expect(
        DailyDrop.fromJson({...data, 'serverNow': data['endsAt']}).live,
        isFalse,
      );
      expect(DailyDrop.fromJson({...data, 'status': 'closed'}).live, isFalse);
    },
  );

  testWidgets(
    'Une participation remplace le bouton de création après actualisation',
    (t) async {
      final api = _Api();
      await _pump(t, const DropScreen(), api);
      expect(find.text('Tee noir'), findsOneWidget);
      expect(find.byKey(const Key('drop.enter')), findsOneWidget);
      api.entry = 'child';
      await t.tap(find.byTooltip('Actualiser'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('drop.enter')), findsNothing);
      expect(find.byKey(const Key('drop.mine')), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Participation supprimée à l’instant : le Drop le dit au lieu de laisser composer pour rien', (t) async {
    await _pump(t, const DropScreen(), _Api()..reason = 'cooldown');
    expect(find.textContaining(RegExp('Partir de la racine', caseSensitive: false)), findsNothing);
    expect(find.textContaining(RegExp('10 minutes', caseSensitive: false)), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Drop absent, inscription fermée', (t) async {
    await _pump(t, const DropScreen(), _Api()..missing = true);
    expect(find.textContaining('Pas de Drop'), findsOneWidget);
    expect(find.byKey(const Key('drop.enter')), findsNothing);
  });

  testWidgets('La pièce obligatoire est déjà sur le canvas', (t) async {
    await _pump(
      t,
      const BuilderScreen(
        parentId: 'root',
        dailyDropId: 'drop',
        imposedId: 'tee',
      ),
      _Api(),
    );
    expect(find.byKey(const Key('canvas.tee')), findsOneWidget);
    expect(find.text('DAILY DROP · COMPOSER'), findsOneWidget);
  });

  testWidgets('XP totale, mission et badge du compte', (t) async {
    await _pump(t, const ProgressScreen(), _Api());
    expect(find.text('Encore 250 XP pour le niveau 3'), findsOneWidget);
    expect(find.text('Aujourd’hui · 50 / 400 XP'), findsOneWidget);
    expect(find.text('TERMINÉE'), findsOneWidget);
    expect(find.text('Premier look'), findsOneWidget);
  });
}
