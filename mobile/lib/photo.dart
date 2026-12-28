import 'dart:typed_data';

import 'package:image/image.dart' as image;

import 'api.dart';

/// Longest side of an uploaded photo. Small print needs the detail.
const longSide = 2400;

const maxJpegBytes = 5 * 1024 * 1024;
const jpegQualities = [91, 80, 65];

/// Keeps the middle nine tenths, which the corners on the screen mark, and
/// drops the location and other details stored in the file.
Uint8List cleanCrop(Uint8List bytes) {
  final decoded = image.decodeImage(bytes);
  if (decoded == null) throw const ScanError('invalid_jpeg');
  final source = image.bakeOrientation(decoded);
  final crop = image.copyCrop(
    source,
    x: source.width ~/ 20,
    y: source.height ~/ 20,
    width: (source.width * .9).ceil(),
    height: (source.height * .9).ceil(),
  );
  final resized = crop.width > longSide || crop.height > longSide
      ? image.copyResize(
          crop,
          width: crop.width >= crop.height ? longSide : null,
          height: crop.height > crop.width ? longSide : null,
          interpolation: image.Interpolation.average,
        )
      : crop;
  final clean = image.Image(
    width: resized.width,
    height: resized.height,
    numChannels: 3,
  );
  image.compositeImage(clean, resized);
  for (final quality in jpegQualities) {
    final jpeg = image.encodeJpg(clean, quality: quality);
    if (jpeg.length <= maxJpegBytes) return jpeg;
  }
  throw const ScanError('image_too_large');
}
