import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'shared_post.dart';

/// Something another app shared to MauZanimo.
class SharedContent {
  final String? text;
  final Uint8List? image;
  const SharedContent({this.text, this.image});
}

/// Posts shared to the app through Android's Share menu, and reading the text
/// in a screenshot. The native side is ShareActivity.kt and ShareReader.kt;
/// elsewhere nothing ever arrives and no text is found.
class ShareInbox {
  ShareInbox._() {
    if (isSupported) {
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'shared') onShared?.call();
      });
    }
  }

  static final ShareInbox instance = ShareInbox._();
  static const _channel = MethodChannel('mauzanimo/share');

  static bool get isSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Called when something arrives while the app is running. HomeScreen sets
  /// it; before that (splash, login) the share simply waits.
  VoidCallback? onShared;

  Future<bool> hasPending() async => await _call<bool>('pending') ?? false;

  /// The waiting share, which is then no longer waiting, or null.
  Future<SharedContent?> take() async {
    final m = await _call<Map<Object?, Object?>>('take');
    if (m == null) return null;
    return SharedContent(text: m['text'] as String?, image: m['image'] as Uint8List?);
  }

  /// The lines of text in [image]; empty when there are none.
  Future<List<OcrLine>> readText(Uint8List image) async {
    final lines = await _call<List<Object?>>('readText', image);
    return [
      for (final l in (lines ?? const []).whereType<Map<Object?, Object?>>())
        OcrLine(
          l['text'] as String,
          Rect.fromLTRB(_unit(l['l']), _unit(l['t']), _unit(l['r']), _unit(l['b'])),
        ),
    ];
  }

  static double _unit(Object? v) => ((v as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);

  Future<T?> _call<T>(String method, [Object? arguments]) async {
    if (!isSupported) return null;
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
