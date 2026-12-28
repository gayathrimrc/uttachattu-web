import 'dart:async';
import 'dart:js_interop';
import 'dart:math';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'api.dart';
import 'photo.dart';

/// The same job as [cleanCrop], done by the browser. It is much faster there,
/// and the page does not freeze. Drawing also drops the location and other
/// details stored in the file.
Future<Uint8List> preparePhoto(XFile photo, {bool mirrored = false}) async {
  final bytes = await photo.readAsBytes();
  final picture = await web.window
      .createImageBitmap(
        web.Blob([bytes.toJS].toJS),
        web.ImageBitmapOptions(imageOrientation: 'from-image'),
      )
      .toDart;
  try {
    final left = picture.width ~/ 20, top = picture.height ~/ 20;
    final wide = (picture.width * .9).ceil(),
        high = (picture.height * .9).ceil();
    final scale = min(1, longSide / max(wide, high));
    final canvas = web.HTMLCanvasElement()
      ..width = max(1, (wide * scale).round())
      ..height = max(1, (high * scale).round());
    final paper = canvas.context2D
      ..imageSmoothingQuality = 'high'
      ..fillStyle = 'white'.toJS
      ..fillRect(0, 0, canvas.width, canvas.height);
    if (mirrored) {
      paper
        ..translate(canvas.width, 0)
        ..scale(-1, 1);
    }
    paper.drawImage(
      picture,
      left,
      top,
      wide,
      high,
      0,
      0,
      canvas.width,
      canvas.height,
    );
    for (final quality in jpegQualities) {
      final done = Completer<web.Blob?>();
      canvas.toBlob(
        ((web.Blob? blob) => done.complete(blob)).toJS,
        'image/jpeg',
        (quality / 100).toJS,
      );
      final jpeg = await done.future;
      if (jpeg == null) throw const ScanError('invalid_jpeg');
      if (jpeg.size <= maxJpegBytes) {
        return (await jpeg.arrayBuffer().toDart).toDart.asUint8List();
      }
    }
    throw const ScanError('image_too_large');
  } finally {
    picture.close();
  }
}

/// Nothing is stored. This lets the browser free the memory.
Future<void> discardPhoto(XFile photo) async {
  if (photo.path.startsWith('blob:')) web.URL.revokeObjectURL(photo.path);
}

/// The camera picture in its true shape, which a browser reports late and
/// changes when a phone is turned.
class LiveCamera extends StatefulWidget {
  const LiveCamera({
    super.key,
    required this.camera,
    required this.mirrored,
    required this.frame,
  });
  final CameraController camera;

  /// The camera plugin mirrors every camera except a back camera, which would
  /// turn the print on a pack backwards. This turns it round again.
  final bool mirrored;
  final Widget Function(double ratio, Widget picture) frame;

  @override
  State<LiveCamera> createState() => _LiveCameraState();
}

class _LiveCameraState extends State<LiveCamera> {
  late final Timer watch;
  double? ratio;

  @override
  void initState() {
    super.initState();
    watch = Timer.periodic(const Duration(milliseconds: 300), (_) => measure());
  }

  void measure() {
    final videos = web.document.querySelectorAll('video');
    for (var i = videos.length - 1; i >= 0; i--) {
      final video = videos.item(i)! as web.HTMLVideoElement;
      if (video.videoWidth == 0 || video.videoHeight == 0) continue;
      final now = video.videoWidth / video.videoHeight;
      if (now != ratio) setState(() => ratio = now);
      return;
    }
  }

  @override
  void dispose() {
    watch.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.camera.value.previewSize;
    final reported = size == null || size.isEmpty ? 4 / 3 : size.aspectRatio;
    return widget.frame(
      ratio ?? reported,
      Transform.flip(
        flipX: widget.mirrored,
        child: widget.camera.buildPreview(),
      ),
    );
  }
}
