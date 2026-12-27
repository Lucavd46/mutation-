import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Ouvre le fil en plein écran comme on le fait à la main : « Pour toi », puis la première tenue de la grille.
Future<void> openFeed(WidgetTester t) async {
  Future<void> settle() async { for (var i = 0; i < 6; i++) { await t.pump(const Duration(milliseconds: 200)); } }
  if (find.byKey(const Key('feed.pager')).evaluate().isNotEmpty) return;
  await t.tap(find.byKey(const Key('feed.mode.0')));
  await settle();
  final tile = find.byWidgetPredicate((w) => w.key is ValueKey<String> && RegExp(r'^feed\.tile\.(?!save\.)').hasMatch((w.key! as ValueKey<String>).value));
  await t.tap(tile.first);
  await settle();
}
