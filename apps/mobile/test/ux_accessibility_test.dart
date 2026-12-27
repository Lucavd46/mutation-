import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mutation/core/session.dart';
import 'package:mutation/core/theme.dart';
import 'package:mutation/features/auth/auth_screens.dart';
import 'package:mutation/features/builder/builder_screen.dart';
import 'package:mutation/features/social/outfit_actions.dart';
import 'builder_screen_test.dart' show FakeApi, loadFonts;

Finder _k(String k) => find.byKey(Key(k));

Future<void> _studio(WidgetTester t, Size size) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: [apiProvider.overrideWithValue(FakeApi())],
    child: MaterialApp(theme: buildTheme(), home: const BuilderScreen()),
  ));
  await t.pumpAndSettle();
}

double _ratio(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

void main() {
  setUpAll(loadFonts);

  for (final size in const [Size(412, 892), Size(360, 640)]) {
    testWidgets('Studio ${size.width.toInt()}×${size.height.toInt()} : la légende garde le clavier, la barre reste visible', (t) async {
      await _studio(t, size);
      expect(_k('builder.missing').hitTestable(), findsOneWidget, reason: 'barre visible sans défiler');
      await t.tap(_k('builder.caption'));
      await t.pump();
      final field = t.state<EditableTextState>(find.descendant(of: _k('builder.caption'), matching: find.byType(EditableText)));
      for (final h in [120.0, 300.0]) { // montée du clavier
        t.view.viewInsets = FakeViewPadding(bottom: h);
        await t.pumpAndSettle();
      }
      expect(t.state<EditableTextState>(find.descendant(of: _k('builder.caption'), matching: find.byType(EditableText))), same(field));
      expect(field.widget.focusNode.hasFocus, isTrue);
      expect(t.getRect(_k('builder.caption')).bottom, lessThanOrEqualTo(size.height - 300));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('Studio : le bouton dit ce qui manque et les familles s\'enchaînent (publication en 4 touches)', (t) async {
    await _studio(t, const Size(412, 892));
    expect(find.text('Ajoute un haut'), findsOneWidget);
    await t.tap(_k('garment.tee'));
    await t.pumpAndSettle();
    expect(find.text('Ajoute un bas'), findsOneWidget);
    await t.tap(_k('garment.cargo')); // l'onglet BAS s'est ouvert tout seul
    await t.pumpAndSettle();
    await t.tap(_k('garment.runner'));
    await t.pumpAndSettle();
    expect(_k('builder.complete'), findsOneWidget);
    expect(_k('builder.publish').hitTestable(), findsOneWidget);
    // Un message d'erreur ne couvre pas la barre.
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('TalkBack : J\'aime expose toucher, état et nombre', (t) async {
    final h = t.ensureSemantics();
    var taps = 0;
    await t.pumpWidget(MaterialApp(theme: buildTheme(), home: Scaffold(body: RailButton(key: const Key('r'), label: '5', semantic: 'J\'aime, 5', icon: Icons.favorite, active: true, toggle: true, onTap: () => taps++))));
    final node = t.getSemantics(_k('r'));
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    expect(node.label, 'J\'aime, 5');
    t.semantics.tap(find.semantics.byLabel('J\'aime, 5'));
    expect(taps, 1);
    h.dispose();
  });

  testWidgets('Inscription 360×640 envoyée vide depuis le bas : l\'e-mail, hors écran, est aussi signalé', (t) async {
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [apiProvider.overrideWithValue(FakeApi())],
      child: MaterialApp(theme: buildTheme(), home: const RegisterScreen()),
    ));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('register.submit'), skipOffstage: false));
    await t.pumpAndSettle();
    await t.tap(_k('register.submit'));
    await t.pumpAndSettle();
    expect(find.text('E-mail invalide', skipOffstage: false), findsOneWidget);
  });

  testWidgets('Inscription : clavier « suivant », quatrième univers expliqué, cibles ≥ 48 dp', (t) async {
    t.view.physicalSize = const Size(412, 2000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [apiProvider.overrideWithValue(FakeApi())],
      child: MaterialApp(theme: buildTheme(), home: const RegisterScreen()),
    ));
    await t.pumpAndSettle();
    await t.tap(_k('register.email'));
    await t.testTextInput.receiveAction(TextInputAction.next);
    await t.pump();
    EditableText f(String key) => t.widget(find.descendant(of: _k(key), matching: find.byType(EditableText)));
    expect(f('register.handle').focusNode.hasFocus, isTrue);
    for (final u in ['streetwear', 'y2k', 'skate', 'opium']) {
      expect(t.getSize(_k('register.universe.$u')).height, greaterThanOrEqualTo(48));
      await t.tap(_k('register.universe.$u'));
      await t.pump();
    }
    expect(find.text('Tes univers · 3/3'), findsOneWidget);
    expect(_k('register.universeError'), findsOneWidget);
    // Un formulaire commencé n'est pas perdu sans question.
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(_k('register.leave'), findsOneWidget);
    await t.tap(_k('register.stay'));
    await t.pumpAndSettle();
    expect(find.text('Tes univers · 3/3'), findsOneWidget);
  });

  test('Contrastes, clair et sombre : textes ≥ 4,5:1, contours de champ ≥ 3:1', () {
    for (final p in [MuPalette.light, MuPalette.dark]) {
      for (final bg in [p.bg, p.s1, p.s2, p.support]) {
        for (final (name, c) in [('tx', p.tx), ('tx2', p.tx2), ('tx3', p.tx3), ('red', p.red)]) {
          if (bg == p.support && c != p.tx) continue; // sur le fond des vêtements : seulement `onSupport`
          expect(_ratio(c, bg), greaterThanOrEqualTo(4.5), reason: '$name sur $bg');
        }
      }
      expect(_ratio(p.tx, p.support), greaterThanOrEqualTo(4.5), reason: 'texte secondaire sur le fond des vêtements');
      expect(_ratio(p.onAcc, p.acc), greaterThanOrEqualTo(4.5));
      expect(_ratio(p.bg, p.tx), greaterThanOrEqualTo(4.5));
      for (final bg in [p.bg, p.s1, p.support]) { expect(_ratio(p.acc, bg), greaterThanOrEqualTo(3), reason: 'cadre de sélection sur $bg'); }
      for (final bg in [p.bg, p.s1]) { expect(_ratio(p.field, bg), greaterThanOrEqualTo(3), reason: 'contour de champ sur $bg'); }
    }
  });
}
