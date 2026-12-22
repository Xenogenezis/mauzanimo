import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:stray_pets_mu/utils/jpeg_metadata.dart';

/// Largest photo stored with a post. Photos are saved as base64 inside the
/// Firestore document (1 MB document limit; `firestore.rules` caps the
/// encoded string at 850,000 characters, about 620 KB of image), so this
/// leaves room for the other fields.
const int kMaxUploadImageBytes = 500 * 1024;

/// Longest side and JPEG quality asked of the picker. A phone photo comes
/// out at roughly 150-350 KB, sharp enough for a full-screen pet photo.
const int _pickSide = 1280;
const int _pickQuality = 75;

/// Progressively smaller (longest side, JPEG quality) attempts used when the
/// picker's own resize was not enough.
const List<(int, int)> _shrinkSteps = [(1024, 70), (800, 60), (640, 50), (480, 40)];

/// Lets the user pick or take a photo and returns it ready to store: resized,
/// compressed to at most [kMaxUploadImageBytes] and with GPS/EXIF metadata
/// removed. Returns null when the user cancels.
///
/// The user never has to find a smaller file: whatever they pick is shrunk
/// until it fits.
Future<Uint8List?> pickUploadImage(ImagePicker picker, ImageSource source) async {
  final picked = await picker.pickImage(
    source: source,
    imageQuality: _pickQuality,
    maxWidth: _pickSide.toDouble(),
    maxHeight: _pickSide.toDouble(),
  );
  if (picked == null) return null;
  var bytes = await picked.readAsBytes();
  if (bytes.length > kMaxUploadImageBytes) {
    // Rare: the picker could not resize the file (some formats and browsers)
    // or the photo is unusually detailed.
    bytes = await compute(shrinkImageToFit, bytes);
  }
  return stripJpegMetadata(bytes);
}

/// Re-encodes [bytes] as a smaller JPEG until it is at most [maxBytes].
///
/// Returns [bytes] unchanged when it already fits or cannot be decoded.
Uint8List shrinkImageToFit(Uint8List bytes, {int maxBytes = kMaxUploadImageBytes}) {
  if (bytes.length <= maxBytes) return bytes;
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return bytes;
  // Rotate the pixels so the result displays upright without EXIF.
  final image = img.bakeOrientation(decoded);

  var out = bytes;
  for (final (side, quality) in _shrinkSteps) {
    final longest = math.max(image.width, image.height);
    final resized = longest <= side
        ? image
        : img.copyResize(
            image,
            width: image.width >= image.height ? side : null,
            height: image.width >= image.height ? null : side,
            interpolation: img.Interpolation.average,
          );
    out = img.encodeJpg(resized, quality: quality);
    if (out.length <= maxBytes) break;
  }
  return out;
}

/// [img.decodeImage] throws on some damaged or non-image files.
img.Image? _decodeOrNull(Uint8List bytes) {
  try {
    return img.decodeImage(bytes);
  } catch (_) {
    return null;
  }
}

/// Width / height of [bytes] as displayed, or null when it is not an image.
double? imageAspectRatio(Uint8List bytes) {
  final decoded = _decodeOrNull(bytes);
  if (decoded == null) return null;
  final image = img.bakeOrientation(decoded);
  return image.width / image.height;
}

/// The part of a photo inside [CropJob.area] (fractions 0..1 of the upright
/// photo) as a JPEG small enough to store, without metadata. Null when the
/// bytes are not an image. Run it with `compute`.
Uint8List? cropToUpload(CropJob job) {
  final decoded = _decodeOrNull(job.bytes);
  if (decoded == null) return null;
  var image = img.bakeOrientation(decoded);
  final a = job.area;
  final x = (a.left * image.width).round().clamp(0, image.width - 1);
  final y = (a.top * image.height).round().clamp(0, image.height - 1);
  image = img.copyCrop(
    image,
    x: x,
    y: y,
    width: (a.width * image.width).round().clamp(1, image.width - x),
    height: (a.height * image.height).round().clamp(1, image.height - y),
  );
  if (math.max(image.width, image.height) > _pickSide) {
    image = img.copyResize(
      image,
      width: image.width >= image.height ? _pickSide : null,
      height: image.width >= image.height ? null : _pickSide,
      interpolation: img.Interpolation.average,
    );
  }
  // A PNG screenshot can carry its own text and location chunks.
  image.exif = img.ExifData();
  image.textData = null;
  return shrinkImageToFit(img.encodeJpg(image, quality: _pickQuality));
}

/// Input of [cropToUpload].
class CropJob {
  final Uint8List bytes;
  final Rect area;
  const CropJob(this.bytes, this.area);
}
