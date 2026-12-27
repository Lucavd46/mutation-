// D-072 : apparence claire par défaut, sombre ou « comme le téléphone », choix gardé d'un lancement à l'autre.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/core/api.dart';
import 'package:mutation/core/session.dart';
import 'package:mutation/core/theme.dart';

class _Store extends TokenStore {
  final data = <String, String>{};
  @override
  Future<String?> read(String k) async => data[k];
  @override
  Future<bool> write(String k, String? v) async { if (v == null) { data.remove(k); } else { data[k] = v; } return true; }
}

Future<void> _launch(WidgetTester t, _Store store) async {
  await t.pumpWidget(ProviderScope(key: UniqueKey(), overrides: [tokenStoreProvider.overrideWithValue(store)], child: MuThemeScope(
    builder: (_, theme) => MaterialApp(theme: theme, home: const _Screen()),
  )));
  await t.pump();
  await t.pump();
}

/// Écran constant : il ne se redessine que si le thème force la mise à jour.
class _Screen extends StatelessWidget {
  const _Screen();
  @override
  Widget build(BuildContext context) => Scaffold(body: ColoredBox(key: const Key('fond'), color: MuColors.bg, child: Text('x', style: MuText.body)));
}

Color _bg(WidgetTester t) => t.widget<ColoredBox>(find.byKey(const Key('fond'))).color;

void main() {
  tearDown(() => MuColors.palette = MuPalette.light);

  testWidgets('Clair sans choix, même si le téléphone est en sombre', (t) async {
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    await _launch(t, _Store());
    expect(_bg(t), MuPalette.light.bg);
  });

  testWidgets('Sombre : appliqué tout de suite à un écran ouvert, retrouvé au lancement suivant', (t) async {
    final store = _Store();
    await _launch(t, store);
    await ProviderScope.containerOf(t.element(find.byType(MaterialApp))).read(themeChoiceProvider.notifier).set(MuThemeChoice.dark);
    await t.pump();
    await t.pump();
    expect(_bg(t), MuPalette.dark.bg);
    expect(t.widget<Text>(find.text('x')).style!.color, MuPalette.dark.tx);
    await _launch(t, store);
    expect(_bg(t), MuPalette.dark.bg);
  });

  testWidgets('Comme le téléphone : suit le réglage du système en direct', (t) async {
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    await _launch(t, _Store()..data['theme.choice'] = 'system');
    expect(_bg(t), MuPalette.light.bg);
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await t.pump();
    await t.pump();
    expect(_bg(t), MuPalette.dark.bg);
  });
}
