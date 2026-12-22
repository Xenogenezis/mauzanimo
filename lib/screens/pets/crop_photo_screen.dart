import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../lang/app_strings.dart';
import '../../providers/language_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/image_upload.dart';

/// Lets the user keep only part of a picture, such as the pet's photo inside
/// a screenshot. Pops with the area in fractions (0..1), or null.
class CropPhotoScreen extends StatefulWidget {
  final Uint8List image;
  final Rect initial;
  const CropPhotoScreen({super.key, required this.image, this.initial = const Rect.fromLTRB(0, 0, 1, 1)});

  @override
  State<CropPhotoScreen> createState() => _CropPhotoScreenState();
}

/// Smallest side of the crop, as a fraction of the picture.
const double _minSide = 0.1;

/// [area] after dragging one corner (or, with [corner] null, all of it) by
/// [delta], kept inside the picture and not too small.
@visibleForTesting
Rect dragCrop(Rect area, Alignment? corner, Offset delta) {
  if (corner == null) {
    final dx = delta.dx.clamp(-area.left, 1 - area.right);
    final dy = delta.dy.clamp(-area.top, 1 - area.bottom);
    return area.shift(Offset(dx, dy));
  }
  var Rect(:left, :top, :right, :bottom) = area;
  if (corner.x < 0) {
    left = (left + delta.dx).clamp(0.0, right - _minSide);
  } else {
    right = (right + delta.dx).clamp(left + _minSide, 1.0);
  }
  if (corner.y < 0) {
    top = (top + delta.dy).clamp(0.0, bottom - _minSide);
  } else {
    bottom = (bottom + delta.dy).clamp(top + _minSide, 1.0);
  }
  return Rect.fromLTRB(left, top, right, bottom);
}

class _CropPhotoScreenState extends State<CropPhotoScreen> {
  late Rect _area = widget.initial;
  late final Future<double?> _ratio = compute(imageAspectRatio, widget.image);

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LanguageProvider>().lang;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(AppStrings.get('share_crop_title', lang)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, _area),
            child: Text(AppStrings.get('share_crop_done', lang),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(AppStrings.get('share_crop_hint', lang),
                textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: FutureBuilder<double?>(
                future: _ratio,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator(color: AppTheme.primary));
                  }
                  final ratio = snap.data;
                  if (ratio == null) {
                    return const Center(child: Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48));
                  }
                  return LayoutBuilder(builder: (_, box) => Center(child: _cropper(box.biggest, ratio)));
                },
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _cropper(Size room, double ratio) {
    // The picture sits half a handle in from the edge of the stack, so the
    // corner handles can be grabbed even when the crop is the whole picture.
    const touch = 44.0;
    const inset = Offset(touch / 2, touch / 2);
    final space = Size(math.max(1, room.width - touch), math.max(1, room.height - touch));
    final size = space.width / space.height > ratio
        ? Size(space.height * ratio, space.height)
        : Size(space.width, space.width / ratio);
    final r = Rect.fromLTRB(
        _area.left * size.width, _area.top * size.height, _area.right * size.width, _area.bottom * size.height);
    final picture = inset & size;
    void drag(Alignment? corner, DragUpdateDetails d) => setState(() {
          _area = dragCrop(_area, corner, Offset(d.delta.dx / size.width, d.delta.dy / size.height));
        });
    return SizedBox(width: size.width + touch, height: size.height + touch, child: Stack(children: [
      Positioned.fromRect(rect: picture, child: Image.memory(widget.image, fit: BoxFit.fill)),
      Positioned.fromRect(rect: picture, child: IgnorePointer(child: CustomPaint(painter: _ShadePainter(r)))),
      Positioned.fromRect(
        rect: r.shift(inset),
        child: GestureDetector(
          key: const Key('crop-area'),
          behavior: HitTestBehavior.opaque,
          onPanUpdate: (d) => drag(null, d),
        ),
      ),
      for (final (corner, at) in [
        (Alignment.topLeft, r.topLeft),
        (Alignment.topRight, r.topRight),
        (Alignment.bottomLeft, r.bottomLeft),
        (Alignment.bottomRight, r.bottomRight),
      ])
        Positioned(
          left: at.dx,
          top: at.dy,
          width: touch,
          height: touch,
          child: GestureDetector(
            key: ValueKey(corner),
            behavior: HitTestBehavior.opaque,
            onPanUpdate: (d) => drag(corner, d),
            child: Center(
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: AppTheme.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                ),
              ),
            ),
          ),
        ),
    ]));
  }
}

/// Darkens what will be cut away.
class _ShadePainter extends CustomPainter {
  final Rect area;
  const _ShadePainter(this.area);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRect(area),
      Paint()..color = Colors.black.withValues(alpha: 0.6),
    );
    canvas.drawRect(
      area,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_ShadePainter old) => old.area != area;
}
