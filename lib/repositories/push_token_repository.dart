import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/rescue_alerts.dart' show mergePushTokens;

/// Languages the Cloud Functions write notifications in.
const List<String> pushLanguages = ['en', 'fr', 'mfe'];

/// The `push_tokens/{uid}` document. Field names and limits mirror
/// firestore.rules (pushTokensDocOk) and functions/index.js.
Map<String, Object?> buildPushTokenDoc({
  required List<String> tokens,
  required String lang,
  Object? updatedAt,
}) =>
    {
      'tokens': tokens,
      'lang': pushLanguages.contains(lang) ? lang : 'en',
      'updatedAt': updatedAt ?? FieldValue.serverTimestamp(),
    };

/// Registers this phone for push notifications about the signed-in user's
/// own activity (adoption updates, sightings of their lost pet) and, for
/// admins, new submissions to review. The Cloud Functions read
/// `push_tokens/{uid}` with the Admin SDK.
///
/// Android only, like rescue alerts: web push needs a VAPID key and a
/// service worker, and iOS is not configured for this project.
class PushTokenService {
  PushTokenService._();
  static final PushTokenService instance = PushTokenService._();

  StreamSubscription<User?>? _authSub;

  String? _uid;

  bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Follows sign-in and sign-out. Call once after Firebase is initialised.
  void start() {
    if (!supported || _authSub != null) return;
    try {
      _authSub = FirebaseAuth.instance.authStateChanges().listen(_onUser);
      FirebaseMessaging.instance.onTokenRefresh.listen((token) {
        final uid = _uid;
        if (uid != null) unawaited(_save(uid, token).catchError((_) {}));
      });
    } catch (_) {
      // Push is optional: never block app start on it.
    }
  }

  Future<void> _onUser(User? user) async {
    final previous = _uid;
    final next = user?.uid;
    if (previous == next) return;
    _uid = next;
    try {
      // Another account (or nobody) now uses this phone: retire the token
      // so the previous account's notifications stop arriving here. The
      // Cloud Functions drop it from their list the next time a send fails.
      if (previous != null) await FirebaseMessaging.instance.deleteToken();
      if (next != null) await _register(next);
    } catch (_) {
      // Offline, or permission refused: try again on the next sign-in.
    }
  }

  Future<void> _register(String uid) async {
    final messaging = FirebaseMessaging.instance;
    // Android 13+ shows the system permission dialog the first time.
    final settings = await messaging.requestPermission();
    if (settings.authorizationStatus == AuthorizationStatus.denied) return;
    final token = await messaging.getToken();
    if (token == null || token.isEmpty) return;
    await _save(uid, token);
  }

  Future<void> _save(String uid, String token) async {
    final ref = FirebaseFirestore.instance.collection('push_tokens').doc(uid);
    // Keep the user's other phones registered.
    var existing = const <Object?>[];
    try {
      final t = (await ref.get()).data()?['tokens'];
      if (t is List) existing = t;
    } catch (_) {
      // First time, or offline: start from this phone only.
    }
    final sp = await SharedPreferences.getInstance();
    await ref.set(buildPushTokenDoc(
      tokens: mergePushTokens(existing, token),
      lang: sp.getString('language') ?? 'en',
    ));
  }
}
