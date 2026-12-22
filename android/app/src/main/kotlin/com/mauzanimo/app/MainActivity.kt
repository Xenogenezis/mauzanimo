package com.mauzanimo.app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var shareChannel: MethodChannel? = null

    // See lib/utils/share_inbox.dart for the Dart side.
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        shareChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mauzanimo/share")
            .apply {
                setMethodCallHandler { call, result ->
                    when (call.method) {
                        "pending" -> result.success(PendingShare.isWaiting)
                        "take" -> result.success(PendingShare.take())
                        "readText" -> ShareReader.readText(
                            applicationContext,
                            call.arguments as? ByteArray,
                            result,
                        )
                        else -> result.notImplemented()
                    }
                }
            }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        shareChannel?.setMethodCallHandler(null)
        shareChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    // ShareActivity just brought the app forward with something to list. At a
    // cold start nobody listens yet; HomeScreen asks for it when it opens.
    override fun onResume() {
        super.onResume()
        if (PendingShare.isWaiting) shareChannel?.invokeMethod("shared", null)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createNotificationChannels()
    }

    // Channels used by the Cloud Functions in functions/index.js (they send
    // with these channelIds). Creating a channel that already exists is a
    // no-op, so this is safe on every start.
    private fun createNotificationChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        manager.createNotificationChannel(
            NotificationChannel(
                "rescue_alerts",
                "Rescue alerts",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply { description = "Rescue requests near the area you chose" },
        )
        manager.createNotificationChannel(
            NotificationChannel(
                "updates",
                "Adoption updates",
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply { description = "News about your adoption requests and lost pets" },
        )
        manager.createNotificationChannel(
            NotificationChannel(
                "admin_alerts",
                "Admin alerts",
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply { description = "New submissions for the team to review" },
        )
    }
}
