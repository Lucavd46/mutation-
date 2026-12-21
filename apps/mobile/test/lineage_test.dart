import 'dart:typed_data' show Uint8List;
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/models.dart';
import 'package:mutation/core/png_export.dart';
import 'package:mutation/core/session.dart';
import 'package:mutation/core/theme.dart';
import 'package:mutation/features/lineage/lineage_screen.dart';
import 'package:mutation/features/lineage/transmission.dart';
import 'builder_screen_test.dart' show loadFonts;

Map<String, dynamic> _node(
  String id,
  int generation, {
  String? parent,
  String status = 'published',
  bool inherited = true,
  bool importedTop = false,
}) {
  final garment = {
    'id': 'j1',
    'name': 'Veste',
    'category': 'jacket',
    'family': 'OUTERWEAR',
  };
  final kept = parent != null && inherited;
  return {
    'id': id,
    'parentId': parent,
    'generation': generation,
    'status': status,
    'author': {'id': id, 'handle': 'stylist$id'},
    if (kept) 'inheritedGarment': garment,
    'pieces': [
      {'garment': garment, 'isInherited': kept},
      {
        'garment': {
          'id': 'tee$id',
          'name': 'Tee $id',
          'category': 'tshirt',
          'family': 'TOP',
          'isPrivate': importedTop,
        },
      },
    ],
  };
}

Lineage _page(bool first) => Lineage.fromJson({
  'lineageCode': 'LAB-42',
  'focus': _node('a', 0),
  'ancestors': [],
  'descendants': {
    'nodes': [
      _node('b', 1, parent: 'a'),
      if (!first) _node('c', 2, parent: 'b'),
    ],
    'page': {'nextCursor': first ? 'opaque-cursor' : null, 'hasMore': first},
  },
});

class _FakeApi extends Api {
  _FakeApi() : super(baseUrl: 'http://127.0.0.1:9', store: TokenStore());
  final calls = <String?>[];
  @override
  Future<Lineage> lineage(String outfitId, {String? cursor}) async {
    calls.add(cursor);
    return _page(cursor == null);
  }
}

void main() {
  setUpAll(loadFonts);

  test('Une pièce importée ne masque pas une tenue publiée ni la transmission de la veste publique', () {
    final root = _node('a', 0, importedTop: true);
    final public = LineageNode.fromJson(root);
    final locked = LineageNode.fromJson({...root, 'status': 'locked'});
    final child = LineageNode.fromJson(_node('b', 1, parent: 'a'));
    expect(public.visible, isTrue);
    expect(public.exportable, isFalse);
    expect(locked.visible, isFalse);
    expect(transmissions([public, child]).single.span, 'G0 → G1');
    expect(transmissions([locked, child]), isEmpty);
  });

  test('Pagination et doublons entre pages', () {
    final page = mergeLineage(_page(true), _page(false));
    expect(page.all.map((n) => n.id), ['a', 'b', 'c']);
    expect(page.nextCursor, isNull);
    expect(transmissions(page.all).single.span, 'G0 → G2');
  });

  test('Chaque branche a son propre passeport, sans saut ni réapparition', () {
    final paths = transmissions([
      ..._page(false).all,
      LineageNode.fromJson(_node('fork', 2, parent: 'b')),
      LineageNode.fromJson(_node('again', 3, parent: 'c', inherited: false)),
      LineageNode.fromJson(_node('gap', 5, parent: 'c')),
      LineageNode.fromJson(_node('hidden', 3, parent: 'c', status: 'locked')),
      LineageNode.fromJson(_node('after', 4, parent: 'hidden')),
    ]);
    expect(paths.map((p) => p.steps.last.id), unorderedEquals(['c', 'fork']));
    expect(paths.every((p) => p.steps.length == 3), isTrue);
  });

  testWidgets(
    'L’arbre pagine, compare, rejoue puis propose un poster anonyme',
    (t) async {
      t.view.physicalSize = const Size(390, 850);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final api = _FakeApi();
      await t.pumpWidget(
        ProviderScope(
          overrides: [apiProvider.overrideWithValue(api)],
          child: MaterialApp(
            theme: buildTheme(),
            home: const LineageScreen(outfitId: 'a'),
          ),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(String key) async {
        await t.tap(find.byKey(Key(key)));
        await t.pumpAndSettle();
      }

      Future<void> back() async {
        t.state<NavigatorState>(find.byType(Navigator)).pop();
        await t.pumpAndSettle();
      }

      await tap('lineage.more');
      expect(api.calls, [null, 'opaque-cursor']);
      expect(find.byKey(const Key('node.c')), findsOneWidget);
      expect(find.byKey(const Key('lineage.more')), findsNothing);
      await tap('dna.compare');
      expect(find.byKey(const Key('dna.slider')), findsOneWidget);
      expect(find.text('+  Tee c'), findsOneWidget);
      await back();
      await tap('dna.passport');
      expect(find.text('TRANSMISSION 02'), findsOneWidget);
      await back();
      await tap('dna.replay');
      await t.tap(find.byKey(const Key('dna.play')));
      await t.pump(const Duration(milliseconds: 1550));
      expect(find.text('G1  /  @stylistb'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 1550));
      expect(find.text('G2  /  @stylistc'), findsOneWidget);
      await back();
      await tap('dna.poster');
      expect(find.textContaining('@stylist'), findsNothing);
      expect(find.byKey(const Key('dna.save')), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Annuler le sélecteur de destination ne valide pas le PNG', (
    t,
  ) async {
    const channel = MethodChannel('app.mutation/png');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'save');
      expect(call.arguments['filename'], 'test.png');
      return false;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    expect(await exportPng(Uint8List(4), 'test.png'), isFalse);
  });
}
