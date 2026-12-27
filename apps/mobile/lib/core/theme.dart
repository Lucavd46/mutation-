import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'session.dart';

/// Jetons de design (D-072) : streetwear éditorial, clair par défaut, sombre sobre.
/// Règle du cobalt : il ne sert qu'à l'action principale et à la sélection. Tout le reste est à l'encre.
class MuPalette {
  const MuPalette({
    required this.brightness, required this.bg, required this.s1, required this.s2, required this.s3, required this.support,
    required this.line, required this.line2, required this.field, required this.tx, required this.tx2, required this.tx3,
    required this.acc, required this.onAcc, required this.accDim, required this.red, required this.scrim, required this.shadow,
  });
  final Brightness brightness;
  /// Fond, surface, surface secondaire, surface désactivée, support des vêtements.
  final Color bg, s1, s2, s3, support;
  /// Filets, contour d'élément interactif, contour de champ (≥ 3:1).
  final Color line, line2, field;
  /// Texte principal, secondaire, tertiaire (tous ≥ 4,5:1 sur bg, s1 et s2).
  final Color tx, tx2, tx3;
  final Color acc, onAcc, accDim, red, scrim, shadow;

  static const light = MuPalette(
    brightness: Brightness.light,
    bg: Color(0xFFF7F7F5), s1: Color(0xFFFFFFFF), s2: Color(0xFFF1F0ED), s3: Color(0xFFE8E7E4), support: Color(0xFFE8E7E4),
    line: Color(0xFFDDDBD6), line2: Color(0xFFBDBBB4), field: Color(0xFF85837C),
    tx: Color(0xFF181818), tx2: Color(0xFF55544F), tx3: Color(0xFF65635D),
    acc: Color(0xFF3454E8), onAcc: Color(0xFFFFFFFF), accDim: Color(0x143454E8), red: Color(0xFFB3261E),
    scrim: Color(0xB3F7F7F5), shadow: Color(0x40181818),
  );

  static const dark = MuPalette(
    brightness: Brightness.dark,
    bg: Color(0xFF191A1D), s1: Color(0xFF25272B), s2: Color(0xFF2E3035), s3: Color(0xFF383B41), support: Color(0xFF5A5E66),
    line: Color(0xFF3A3D43), line2: Color(0xFF565A62), field: Color(0xFF8A8F99),
    tx: Color(0xFFF5F5F3), tx2: Color(0xFFC0C1C5), tx3: Color(0xFFA6A8AE),
    acc: Color(0xFFA8B9FF), onAcc: Color(0xFF191A1D), accDim: Color(0x24A8B9FF), red: Color(0xFFFF9A8F),
    scrim: Color(0xB3191A1D), shadow: Color(0x66000000),
  );
}

/// Couleurs sémantiques du thème affiché.
abstract final class MuColors {
  static MuPalette palette = MuPalette.light;
  static bool get isDark => palette.brightness == Brightness.dark;
  static Color get bg => palette.bg;
  static Color get s1 => palette.s1;
  static Color get s2 => palette.s2;
  static Color get s3 => palette.s3;
  /// Fond posé sous un vêtement : pierre en clair, gris moyen en sombre (une pièce noire y reste lisible).
  static Color get support => palette.support;
  /// Texte posé sur [support].
  static Color get onSupport => palette.tx;
  static Color get line => palette.line;
  static Color get line2 => palette.line2;
  static Color get field => palette.field;
  static Color get tx => palette.tx;
  static Color get tx2 => palette.tx2;
  static Color get tx3 => palette.tx3;
  /// Action principale et sélection, rien d'autre.
  static Color get acc => palette.acc;
  static Color get onAcc => palette.onAcc;
  static Color get accDim => palette.accDim;
  /// Encre pleine (pastille, étiquette, puce choisie) et texte posé dessus.
  static Color get ink => palette.tx;
  static Color get onInk => palette.bg;
  static Color get red => palette.red;
  static Color get scrim => palette.scrim;
  static Color get shadow => palette.shadow;
}

/// Espacements : une seule échelle.
abstract final class MuSpace {
  static const xs = 4.0, sm = 8.0, md = 12.0, lg = 16.0, xl = 24.0, xxl = 32.0;
  /// Cible tactile minimale (Android).
  static const target = 48.0;
}

abstract final class MuRadius {
  static const tag = BorderRadius.all(Radius.circular(6));
  static const control = BorderRadius.all(Radius.circular(10));
  static const card = BorderRadius.all(Radius.circular(14));
  static const sheet = BorderRadius.vertical(top: Radius.circular(20));
  static const pill = BorderRadius.all(Radius.circular(24));
}

/// Durées : courtes, et nulles quand le système demande moins de mouvement.
abstract final class MuMotion {
  static const quick = Duration(milliseconds: 140);
  static const base = Duration(milliseconds: 220);
  static const slow = Duration(milliseconds: 320);
  static Duration of(BuildContext context, Duration d) => MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;
}

abstract final class MuFonts {
  static const family = 'Inter';
  /// Corps optique des grands titres (dessin « Inter Display »).
  static const display = [FontVariation('opsz', 32)];
  /// Chiffres de largeur constante : compteurs, dates, codes.
  static const figures = [FontFeature.tabularFigures()];
}

abstract final class MuText {
  static TextStyle _title(double size, double height, double spacing) => TextStyle(
      fontFamily: MuFonts.family, fontVariations: MuFonts.display, fontWeight: FontWeight.w600, fontSize: size, height: height, letterSpacing: size * spacing, color: MuColors.tx);
  static TextStyle _text(double size, FontWeight weight, double height, Color color, {List<FontFeature>? features}) =>
      TextStyle(fontFamily: MuFonts.family, fontSize: size, fontWeight: weight, height: height, letterSpacing: 0, color: color, fontFeatures: features);

  static TextStyle get hero => _title(56, 0.98, -0.03);
  static TextStyle get d1 => _title(38, 1.04, -0.026);
  static TextStyle get d2 => _title(28, 1.12, -0.022);
  static TextStyle get d3 => _title(21, 1.2, -0.016);
  static TextStyle get h1 => _title(20, 1.25, -0.012);
  static TextStyle get h2 => _text(17, FontWeight.w600, 1.3, MuColors.tx);
  static TextStyle get body => _text(15, FontWeight.w400, 1.42, MuColors.tx);
  static TextStyle get sm => _text(14, FontWeight.w400, 1.38, MuColors.tx2);
  static TextStyle get label => _text(13, FontWeight.w500, 1.3, MuColors.tx2, features: MuFonts.figures);
  static TextStyle get caption => _text(12, FontWeight.w500, 1.3, MuColors.tx3, features: MuFonts.figures);
}

/// Une seule famille d'icônes : Material au trait. La version pleine ne sert qu'à l'état « actif ».
abstract final class MuIcons {
  static const warning = Icons.warning_amber_rounded;
  static const add = Icons.add;
  static const addCircle = Icons.add_circle_outline;
  static const addPhoto = Icons.add_a_photo_outlined;
  static const alerts = Icons.notifications_none;
  static const alignCenter = Icons.align_horizontal_center;
  static const back = Icons.arrow_back;
  static const badge = Icons.workspace_premium_outlined;
  static const block = Icons.block;
  static const box = Icons.inventory_2_outlined;
  static const camera = Icons.photo_camera_outlined;
  static const center = Icons.center_focus_strong;
  static const check = Icons.check;
  static const close = Icons.close;
  static const code = Icons.tag;
  static const collection = Icons.collections_bookmark_outlined;
  static const compare = Icons.compare;
  static const create = Icons.add_box_outlined;
  static const delete = Icons.delete_outline;
  static const down = Icons.arrow_downward;
  static const download = Icons.download_outlined;
  static const drop = Icons.event_outlined;
  static const duplicate = Icons.copy_all;
  static const expand = Icons.open_in_full;
  static const fit = Icons.crop_free;
  static const flag = Icons.flag_outlined;
  static const fold = Icons.expand_less;
  static const folder = Icons.folder_outlined;
  static const follow = Icons.person_add_alt;
  static const forward = Icons.arrow_forward;
  static const gallery = Icons.photo_library_outlined;
  static const garment = Icons.checkroom_outlined;
  static const grid = Icons.grid_view_outlined;
  static const hide = Icons.visibility_off_outlined;
  static const history = Icons.history;
  static const home = Icons.home_outlined;
  static const ideas = Icons.style_outlined;
  static const image = Icons.image_outlined;
  static const level = Icons.trending_up;
  static const like = Icons.favorite_border;
  static const liked = Icons.favorite;
  static const minus = Icons.remove;
  static const missingImage = Icons.broken_image_outlined;
  static const more = Icons.more_horiz;
  static const mutate = Icons.call_split;
  static const next = Icons.chevron_right;
  static const pauseCircle = Icons.pause_circle_outline;
  static const person = Icons.person_outline;
  static const play = Icons.play_arrow;
  static const playCircle = Icons.play_circle_outline;
  static const previous = Icons.chevron_left;
  static const private = Icons.lock_outline;
  static const redo = Icons.redo;
  static const refresh = Icons.refresh;
  static const removeCircle = Icons.remove_circle_outline;
  static const replay = Icons.replay;
  static const rotate3d = Icons.threesixty;
  static const rotateLeft = Icons.rotate_left;
  static const rotateRight = Icons.rotate_right;
  static const save = Icons.bookmark_border;
  static const saved = Icons.bookmark;
  static const search = Icons.search;
  static const selected = Icons.check_circle;
  static const settings = Icons.settings_outlined;
  static const show = Icons.visibility_outlined;
  static const shrink = Icons.close_fullscreen;
  static const skipNext = Icons.skip_next;
  static const skipPrevious = Icons.skip_previous;
  static const tag = Icons.local_offer_outlined;
  static const templates = Icons.dashboard_customize_outlined;
  static const theme = Icons.contrast;
  static const toBack = Icons.flip_to_back;
  static const toFront = Icons.flip_to_front;
  static const tree = Icons.account_tree_outlined;
  static const tune = Icons.tune;
  static const undo = Icons.undo;
  static const unfold = Icons.expand_more;
  static const unlock = Icons.lock_open;
  static const up = Icons.arrow_upward;
}

ThemeData buildTheme([MuPalette? palette]) {
  final p = palette ?? MuColors.palette;
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(borderRadius: MuRadius.control, borderSide: BorderSide(color: c, width: w));
  final control = WidgetStatePropertyAll<OutlinedBorder>(const RoundedRectangleBorder(borderRadius: MuRadius.control));
  return ThemeData(
    brightness: p.brightness,
    scaffoldBackgroundColor: p.bg,
    canvasColor: p.bg,
    fontFamily: MuFonts.family,
    colorScheme: ColorScheme(
      brightness: p.brightness,
      primary: p.acc, onPrimary: p.onAcc, secondary: p.tx, onSecondary: p.bg,
      surface: p.s1, onSurface: p.tx, onSurfaceVariant: p.tx2, error: p.red, onError: p.bg,
      surfaceContainerHighest: p.s3, surfaceContainerHigh: p.s2, surfaceContainer: p.s2, surfaceContainerLow: p.s1,
      outline: p.line2, outlineVariant: p.line, surfaceTint: Colors.transparent,
    ),
    iconTheme: IconThemeData(color: p.tx, size: 24),
    textSelectionTheme: TextSelectionThemeData(cursorColor: p.tx, selectionColor: p.acc.withValues(alpha: 0.22), selectionHandleColor: p.acc),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: p.s1, border: border(p.field), enabledBorder: border(p.field),
      focusedBorder: border(p.tx, 1.8), errorBorder: border(p.red), focusedErrorBorder: border(p.red, 1.8),
      labelStyle: MuText.body.copyWith(color: p.tx2),
      floatingLabelStyle: MuText.label.copyWith(color: p.tx),
      helperStyle: MuText.label.copyWith(fontWeight: FontWeight.w400),
      errorStyle: MuText.label.copyWith(color: p.red),
      hintStyle: MuText.body.copyWith(color: p.tx3),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
    textButtonTheme: TextButtonThemeData(style: ButtonStyle(foregroundColor: WidgetStatePropertyAll(p.tx), shape: control)),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.tx, contentTextStyle: MuText.body.copyWith(color: p.bg), actionTextColor: p.bg, behavior: SnackBarBehavior.floating,
      shape: const RoundedRectangleBorder(borderRadius: MuRadius.control), elevation: 2,
    ),
    checkboxTheme: CheckboxThemeData(shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(4))), side: BorderSide(color: p.field, width: 1.5)),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.onAcc : p.field),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.acc : p.s2),
      trackOutlineColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.acc : p.field),
    ),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: p.s1, surfaceTintColor: Colors.transparent, shape: const RoundedRectangleBorder(borderRadius: MuRadius.sheet), clipBehavior: Clip.antiAlias),
    popupMenuTheme: PopupMenuThemeData(color: p.s1, surfaceTintColor: Colors.transparent, textStyle: MuText.body, shape: RoundedRectangleBorder(borderRadius: MuRadius.control, side: BorderSide(color: p.line))),
    listTileTheme: ListTileThemeData(iconColor: p.tx, textColor: p.tx, titleTextStyle: MuText.body),
    dividerTheme: DividerThemeData(color: p.line, thickness: 1, space: 1),
    dialogTheme: DialogThemeData(backgroundColor: p.s1, surfaceTintColor: Colors.transparent, shape: const RoundedRectangleBorder(borderRadius: MuRadius.card), titleTextStyle: MuText.d3, contentTextStyle: MuText.body),
    sliderTheme: SliderThemeData(activeTrackColor: p.tx, thumbColor: p.tx, inactiveTrackColor: p.line2, overlayColor: p.tx.withValues(alpha: 0.08)),
    appBarTheme: AppBarTheme(
      backgroundColor: p.bg, foregroundColor: p.tx, surfaceTintColor: Colors.transparent, elevation: 0, scrolledUnderElevation: 0, centerTitle: false,
      titleTextStyle: MuText.h2, systemOverlayStyle: systemBars(p),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.tx, linearTrackColor: p.s3, circularTrackColor: Colors.transparent),
    splashFactory: InkRipple.splashFactory,
    splashColor: p.tx.withValues(alpha: 0.06), highlightColor: p.tx.withValues(alpha: 0.04),
  );
}

/// Barres d'état et de navigation Android lisibles sur le fond du thème.
SystemUiOverlayStyle systemBars(MuPalette p) {
  final icons = p.brightness == Brightness.light ? Brightness.dark : Brightness.light;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent, statusBarIconBrightness: icons, statusBarBrightness: p.brightness,
    systemNavigationBarColor: p.bg, systemNavigationBarIconBrightness: icons, systemNavigationBarDividerColor: p.bg,
  );
}

enum MuThemeChoice {
  light('Clair'), dark('Sombre'), system('Comme le téléphone');
  const MuThemeChoice(this.label);
  final String label;
}

/// Choix du thème, gardé sur le téléphone. Clair tant que rien n'est choisi.
class ThemeChoice extends Notifier<MuThemeChoice> {
  static const _key = 'theme.choice';
  bool _touched = false;

  @override
  MuThemeChoice build() {
    ref.read(tokenStoreProvider).read(_key).then((v) {
      if (_touched || !ref.mounted) return;
      state = MuThemeChoice.values.where((c) => c.name == v).firstOrNull ?? MuThemeChoice.light;
    });
    return MuThemeChoice.light;
  }

  Future<void> set(MuThemeChoice c) {
    _touched = true;
    state = c;
    return ref.read(tokenStoreProvider).write(_key, c.name);
  }
}

final themeChoiceProvider = NotifierProvider<ThemeChoice, MuThemeChoice>(ThemeChoice.new);

MuPalette paletteFor(MuThemeChoice choice, Brightness system) =>
    choice == MuThemeChoice.dark || (choice == MuThemeChoice.system && system == Brightness.dark) ? MuPalette.dark : MuPalette.light;

/// Pose la palette puis redessine tout l'arbre : les écrans ouverts lisent [MuColors] sans dépendre d'un InheritedWidget.
class MuThemeScope extends ConsumerStatefulWidget {
  const MuThemeScope({super.key, required this.builder});
  final Widget Function(BuildContext context, ThemeData theme) builder;
  @override
  ConsumerState<MuThemeScope> createState() => _MuThemeScopeState();
}

class _MuThemeScopeState extends ConsumerState<MuThemeScope> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() => setState(() {});

  void _repaint(Element e) {
    e.markNeedsBuild();
    if (e is RenderObjectElement) e.renderObject.markNeedsPaint();
    e.visitChildren(_repaint);
  }

  @override
  Widget build(BuildContext context) {
    final p = paletteFor(ref.watch(themeChoiceProvider), WidgetsBinding.instance.platformDispatcher.platformBrightness);
    if (!identical(p, MuColors.palette)) {
      MuColors.palette = p;
      WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) (context as Element).visitChildren(_repaint); });
    }
    return widget.builder(context, buildTheme(p));
  }
}
