package com.mauzanimo.app

import android.app.Activity
import android.content.ContentResolver
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import java.io.ByteArrayOutputStream
import kotlin.concurrent.thread

/** What another app shared, held in memory until the listing form takes it. */
object PendingShare {
    private var content: Map<String, Any?>? = null

    val isWaiting: Boolean
        @Synchronized get() = content != null

    @Synchronized
    fun put(text: String?, image: ByteArray?) {
        content = mapOf("text" to text, "image" to image)
    }

    @Synchronized
    fun take(): Map<String, Any?>? = content.also { content = null }
}

/**
 * Receives "Share > MauZanimo" from other apps. It copies the shared text or
 * picture (the permission to read it ends with this activity) and brings the
 * app itself forward, so a share never starts a second copy of the app inside
 * the app it came from.
 */
class ShareActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val shared = intent
        val fromHistory = shared.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (shared.action != Intent.ACTION_SEND || fromHistory) {
            finish()
            return
        }
        val text = shared.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()?.take(MAX_TEXT)
        val uri = streamOf(shared)
        thread {
            val image = uri?.let(::readImage)
            runOnUiThread {
                if (!isDestroyed) {
                    if (!text.isNullOrBlank() || image != null) PendingShare.put(text, image)
                    startActivity(
                        Intent(this, MainActivity::class.java).addFlags(
                            Intent.FLAG_ACTIVITY_NEW_TASK or
                                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                                Intent.FLAG_ACTIVITY_SINGLE_TOP,
                        ),
                    )
                    finish()
                }
            }
        }
    }

    private fun streamOf(intent: Intent): Uri? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(Intent.EXTRA_STREAM) as? Uri
        }

    private fun readImage(uri: Uri): ByteArray? {
        // Only content from other apps: a file:// path or our own provider
        // would let another app point us at MauZanimo's private files.
        if (uri.scheme != ContentResolver.SCHEME_CONTENT) return null
        if (uri.authority.orEmpty().startsWith(packageName)) return null
        return try {
            contentResolver.openInputStream(uri)?.use { input ->
                val out = ByteArrayOutputStream()
                val buffer = ByteArray(64 * 1024)
                while (true) {
                    val n = input.read(buffer)
                    if (n < 0) break
                    if (out.size() + n > MAX_IMAGE_BYTES) return null
                    out.write(buffer, 0, n)
                }
                out.toByteArray().takeIf { it.isNotEmpty() }
            }
        } catch (e: Exception) {
            null
        }
    }

    private companion object {
        const val MAX_TEXT = 20_000
        const val MAX_IMAGE_BYTES = 20 * 1024 * 1024
    }
}
