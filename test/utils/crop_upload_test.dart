import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/painting.dart' show Alignment;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:stray_pets_mu/screens/pets/crop_photo_screen.dart';
import 'package:stray_pets_mu/utils/image_upload.dart';

void main() {
  test('keeps only the chosen area, as a JPEG', () {
    final shot = img.Image(width: 1080, height: 2400);
    img.fill(shot, color: img.ColorRgb8(255, 255, 255));
    img.fillRect(shot, x1: 0, y1: 600, x2: 1079, y2: 1799, color: img.ColorRgb8(200, 0, 0));
    shot.textData = {'Author': 'Someone'};
    final out = cropToUpload(CropJob(img.encodePng(shot), const Rect.fromLTRB(0, 0.25, 1, 0.75)))!;
    expect(out.sublist(0, 2), [0xFF, 0xD8]);
    expect(out.length, lessThanOrEqualTo(kMaxUploadImageBytes));
    expect(String.fromCharCodes(out), isNot(contains('Someone')));
    final photo = img.decodeJpg(out)!;
    expect((photo.width, photo.height), (1080, 1200));
    for (final y in [3, 600, 1196]) {
      expect(photo.getPixel(540, y).r, greaterThan(180));
      expect(photo.getPixel(540, y).g, lessThan(40));
    }
  });

  test('not a picture', () {
    final bytes = Uint8List.fromList([1, 2, 3]);
    expect(cropToUpload(CropJob(bytes, const Rect.fromLTRB(0, 0, 1, 1))), isNull);
    expect(imageAspectRatio(bytes), isNull);
  });

  test('dragging stays inside the picture and keeps a minimum size', () {
    const area = Rect.fromLTRB(0.2, 0.2, 0.8, 0.8);
    expect(dragCrop(area, null, const Offset(5, -5)), rectMoreOrLessEquals(const Rect.fromLTRB(0.4, 0, 1, 0.6), epsilon: 1e-9));
    expect(dragCrop(area, Alignment.topLeft, const Offset(5, 5)), rectMoreOrLessEquals(const Rect.fromLTRB(0.7, 0.7, 0.8, 0.8), epsilon: 1e-9));
    expect(dragCrop(area, Alignment.bottomRight, const Offset(5, 5)), rectMoreOrLessEquals(const Rect.fromLTRB(0.2, 0.2, 1, 1), epsilon: 1e-9));
  });
}
