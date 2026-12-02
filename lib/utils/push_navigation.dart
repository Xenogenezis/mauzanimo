import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../screens/admin/admin_dashboard.dart';
import '../screens/notifications/notifications_screen.dart';
import '../screens/rescue/rescue_list_screen.dart';

/// Navigator of the main app, so a tapped notification can open a screen.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

/// Where a tapped phone notification leads. The `type` data field is set by
/// the Cloud Functions in functions/index.js.
enum PushTarget {
  /// notifyNearbyRescuers: a rescue request near a volunteer.
  rescue,

  /// pushInAppNotification: an adoption update or a sighting for the user.
  notifications,

  /// alertAdmins*: a new submission for the team to review.
  admin,
}

PushTarget? pushTargetOf(Map<String, dynamic> data) => switch (data['type']) {
      'rescue' => PushTarget.rescue,
      'notification' => PushTarget.notifications,
      'admin' => PushTarget.admin,
      _ => null,
    };

/// A rescue notification (data `type: rescue`).
bool isRescuePush(Map<String, dynamic> data) => pushTargetOf(data) == PushTarget.rescue;

PushTarget? _pending;

/// The screen to open once if the app was launched by tapping a
/// notification. HomeScreen calls this when it first appears, because at
/// launch the splash and login flow still own the navigator.
PushTarget? takePendingPushOpen() {
  final pending = _pending;
  _pending = null;
  return pending;
}

@visibleForTesting
void setPendingPushOpenForTest(PushTarget? value) => _pending = value;

void openRescueList(NavigatorState navigator) {
  navigator.push(MaterialPageRoute(builder: (_) => const RescueListScreen()));
}

void openPushTarget(NavigatorState navigator, PushTarget target) {
  switch (target) {
    case PushTarget.rescue:
      openRescueList(navigator);
    case PushTarget.notifications:
      navigator.push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
    case PushTarget.admin:
      // The dashboard checks the role itself; only admins are sent these.
      navigator.push(MaterialPageRoute(builder: (_) => const AdminDashboard()));
  }
}

/// Opens the right screen when a notification is tapped. Call once after
/// Firebase is initialised. Does nothing where push is not set up.
Future<void> initPushNavigation() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  try {
    // App was closed: remember it for HomeScreen.
    final initial = await FirebaseMessaging.instance.getInitialMessage();
    if (initial != null) _pending = pushTargetOf(initial.data);

    // App was in the background: go straight there.
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      final target = pushTargetOf(message.data);
      if (target == null) return;
      final navigator = appNavigatorKey.currentState;
      if (navigator != null) {
        openPushTarget(navigator, target);
      } else {
        _pending = target;
      }
    });
  } catch (_) {
    // Push is optional: never block app start on it.
  }
}
