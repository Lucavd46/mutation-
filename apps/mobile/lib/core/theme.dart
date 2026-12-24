import 'package:material_ui/material_ui.dart';

/// Design tokens AFTERHOURS LAB (prototypes/e-lab/css/tokens.css, D-025) — 70 % Afterhours, 30 % Specimen.
abstract final class MuColors {
  static const bg = Color(0xFF080808);
  static const s1 = Color(0xFF121212);
  static const s2 = Color(0xFF202020);
  static const s3 = Color(0xFF2A2A28);
  static const line = Color(0xFF2C2C2A);
  static const line2 = Color(0xFF3A3A37);
  static const field = Color(0xFF6A6A64); // contour de champ (≥ 3:1 sur bg et s1)
  static const tx = Color(0xFFF5F5F0);
  static const tx2 = Color(0xFFA3A39C);
  static const tx3 = Color(0xFF87877F);
  static const acc = Color(0xFFC3FF00); // MUTATE, héritée, génération active, succès
  static const onAcc = Color(0xFF080808);
  static const accDim = Color(0x24C3FF00);
  static const cobalt = Color(0xFF4C6BFF); // lignée / branches — jamais une action
  static const cobaltText = Color(0xFF7489FF); // même rôle, pour du texte (≥ 4,5:1 sur tous les fonds)
  static const cobaltDim = Color(0x2E4C6BFF);
  static const red = Color(0xFFFF3D2E); // erreurs
  static const floor = Color(0xFF1F1F1D); // sol des écrans
  static const floorLit = Color(0xFF363633); // sol photo éclairé, sous un vêtement seul
}

abstract final class MuFonts {
  static const display = 'Anton';
  static const ui = 'InterTight';
  static const mono = 'IBMPlexMono';
}

abstract final class MuText {
  static const hero = TextStyle(fontFamily: MuFonts.display, fontSize: 64, height: 0.95, color: MuColors.tx);
  static const d1 = TextStyle(fontFamily: MuFonts.display, fontSize: 48, height: 1.05, color: MuColors.tx);
  static const d2 = TextStyle(fontFamily: MuFonts.display, fontSize: 34, height: 1.1, color: MuColors.tx);
  static const d3 = TextStyle(fontFamily: MuFonts.display, fontSize: 24, height: 1.15, color: MuColors.tx);
  static const h1 = TextStyle(fontFamily: MuFonts.ui, fontSize: 22, fontWeight: FontWeight.w700, color: MuColors.tx);
  static const h2 = TextStyle(fontFamily: MuFonts.ui, fontSize: 18, fontWeight: FontWeight.w600, color: MuColors.tx);
  static const body = TextStyle(fontFamily: MuFonts.ui, fontSize: 15, height: 1.4, color: MuColors.tx);
  static const sm = TextStyle(fontFamily: MuFonts.ui, fontSize: 14, height: 1.35, color: MuColors.tx2);
  static const mono = TextStyle(fontFamily: MuFonts.mono, fontSize: 12, letterSpacing: 0.96, color: MuColors.tx2, fontWeight: FontWeight.w500);
  static const monoSm = TextStyle(fontFamily: MuFonts.mono, fontSize: 11, letterSpacing: 0.88, color: MuColors.tx3, fontWeight: FontWeight.w500);
}

ThemeData buildTheme() {
  const border = OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: MuColors.field));
  return ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: MuColors.bg,
    fontFamily: MuFonts.ui,
    colorScheme: const ColorScheme.dark(
      primary: MuColors.acc, onPrimary: MuColors.onAcc, secondary: MuColors.cobalt,
      surface: MuColors.s1, onSurface: MuColors.tx, error: MuColors.red,
      outline: MuColors.line2, outlineVariant: MuColors.line, // sinon Material 3 trace des filets blancs
    ),
    textSelectionTheme: const TextSelectionThemeData(cursorColor: MuColors.acc, selectionColor: MuColors.accDim, selectionHandleColor: MuColors.acc),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true, fillColor: MuColors.s1, border: border, enabledBorder: border,
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: MuColors.acc, width: 1.5)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: MuColors.red)),
      labelStyle: TextStyle(fontFamily: MuFonts.mono, fontSize: 12, letterSpacing: 0.96, color: MuColors.tx2),
      floatingLabelStyle: TextStyle(fontFamily: MuFonts.mono, fontSize: 12, letterSpacing: 0.96, color: MuColors.acc),
      helperStyle: TextStyle(fontFamily: MuFonts.ui, fontSize: 13, color: MuColors.tx2),
      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: MuColors.s2, contentTextStyle: MuText.body, behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(side: BorderSide(color: MuColors.line2)),
    ),
    dividerTheme: const DividerThemeData(color: MuColors.line, thickness: 1, space: 1),
    dialogTheme: const DialogThemeData(backgroundColor: MuColors.s1, shape: RoundedRectangleBorder(side: BorderSide(color: MuColors.line2))),
    appBarTheme: const AppBarTheme(backgroundColor: MuColors.bg, surfaceTintColor: Colors.transparent, elevation: 0, scrolledUnderElevation: 0),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: MuColors.acc),
    splashFactory: InkRipple.splashFactory,
  );
}
