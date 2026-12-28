import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';

import 'photo.dart';

/// Only a browser can mirror a photo, so [mirrored] is ignored here.
Future<Uint8List> preparePhoto(XFile photo, {bool mirrored = false}) async =>
    _inBackground(await photo.readAsBytes());

/// Keep this a function of its own. A closure made inside a screen can carry
/// the whole screen along, and an isolate refuses to accept that.
Future<Uint8List> _inBackground(Uint8List bytes) =>
    Isolate.run(() => cleanCrop(bytes));

/// Deletes the app's own copy, not a photo in the gallery.
Future<void> discardPhoto(XFile photo) => File(photo.path).delete();

class LiveCamera extends StatelessWidget {
  const LiveCamera({
    super.key,
    required this.camera,
    required this.mirrored,
    required this.frame,
  });
  final CameraController camera;
  final bool mirrored;
  final Widget Function(double ratio, Widget picture) frame;

  @override
  Widget build(BuildContext context) {
    // A phone's sensor lies on its side.
    final size = camera.value.previewSize!;
    return frame(size.height / size.width, CameraPreview(camera));
  }
}
