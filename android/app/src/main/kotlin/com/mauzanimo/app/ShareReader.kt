package com.mauzanimo.app

import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

/** Finds the lines of text in a picture. Runs on the phone; nothing is uploaded. */
object ShareReader {
    /**
     * Answers with a list of {text, l, t, r, b}, the box in fractions of the
     * picture, or an empty list when the picture cannot be read.
     */
    fun readText(context: Context, bytes: ByteArray?, result: MethodChannel.Result) {
        if (bytes == null || bytes.isEmpty()) {
            result.success(emptyList<Any>())
            return
        }
        val main = Handler(Looper.getMainLooper())
        thread {
            var file: File? = null
            try {
                // Through a file, so a rotated camera photo is turned upright.
                file = File.createTempFile("share", ".img", context.cacheDir)
                file.writeBytes(bytes)
                val image = InputImage.fromFilePath(context, Uri.fromFile(file))
                val w = image.width.toFloat()
                val h = image.height.toFloat()
                main.post { recognise(image, w, h, result) }
            } catch (e: Throwable) { // OutOfMemoryError on a huge picture too
                main.post { result.success(emptyList<Any>()) }
            } finally {
                file?.delete()
            }
        }
    }

    private fun recognise(image: InputImage, w: Float, h: Float, result: MethodChannel.Result) {
        val recognizer = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
        recognizer.process(image).addOnCompleteListener { task ->
            val lines = if (task.isSuccessful) {
                task.result.textBlocks.flatMap { it.lines }.mapNotNull { line ->
                    line.boundingBox?.let { b ->
                        mapOf(
                            "text" to line.text,
                            "l" to (b.left / w).toDouble(),
                            "t" to (b.top / h).toDouble(),
                            "r" to (b.right / w).toDouble(),
                            "b" to (b.bottom / h).toDouble(),
                        )
                    }
                }
            } else {
                emptyList()
            }
            recognizer.close()
            result.success(lines)
        }
    }
}
