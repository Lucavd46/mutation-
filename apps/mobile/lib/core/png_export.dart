import 'dart:typed_data';
import 'package:flutter/services.dart' show MethodChannel;

/// Android's document picker grants access only to the selected destination.
Future<bool> exportPng(Uint8List bytes, String filename) async {
  const channel = MethodChannel('app.mutation/png');
  return await channel.invokeMethod<bool>('save', {
        'bytes': bytes,
        'filename': filename,
      }) ??
      false;
}
