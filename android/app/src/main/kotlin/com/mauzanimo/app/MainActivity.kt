package com.mauzanimo.app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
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
