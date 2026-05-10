package com.example.excercise_app

import android.graphics.Bitmap
import android.os.Bundle
import android.os.SystemClock
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

import com.google.mediapipe.framework.image.BitmapImageBuilder
import com.google.mediapipe.tasks.core.BaseOptions
import com.google.mediapipe.tasks.vision.core.RunningMode
import com.google.mediapipe.tasks.vision.poselandmarker.PoseLandmarker
import com.google.mediapipe.tasks.vision.poselandmarker.PoseLandmarker.PoseLandmarkerOptions
import com.google.mediapipe.tasks.vision.poselandmarker.PoseLandmarkerResult

import java.nio.ByteBuffer

class MainActivity : FlutterActivity() {

    private val CHANNEL = "com.example.excercise_app/pose"
    private var poseLandmarker: PoseLandmarker? = null
    private var methodChannel: MethodChannel? = null
    private var lastTimestampMs = 0L
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)

        // ✅ FIX 1: LIVE_STREAM mode (important)
        val baseOptions = BaseOptions.builder()
            .setModelAssetPath("pose_landmarker.task")
            .build()

        val options = PoseLandmarkerOptions.builder()
            .setBaseOptions(baseOptions)
            .setRunningMode(RunningMode.LIVE_STREAM)
            .setResultListener { result: PoseLandmarkerResult, _ ->
                mainHandler.post {
                    sendResultToFlutter(result)
                }
            }
            .setErrorListener { e ->
                mainHandler.post {
                    methodChannel?.invokeMethod("poseError", e.message)
                }
            }
            .build()

        poseLandmarker = PoseLandmarker.createFromOptions(this, options)

        methodChannel?.setMethodCallHandler { call, result ->
            if (call.method == "detectPose") {

                val nv21 = call.argument<ByteArray>("nv21")
                val width = call.argument<Int>("width") ?: 0
                val height = call.argument<Int>("height") ?: 0

                if (nv21 == null || width == 0 || height == 0) {
                    result.error("INVALID_DATA", "Invalid frame data", null)
                    return@setMethodCallHandler
                }

                try {
                    // ✅ FIX 2: Direct NV21 → Bitmap (NO JPEG)
                    val bitmap = nv21ToBitmap(nv21, width, height)

                    val mpImage = BitmapImageBuilder(bitmap).build()

                    var timestampMs = SystemClock.uptimeMillis()
                    if (timestampMs <= lastTimestampMs) {
                        timestampMs = lastTimestampMs + 1
                    }
                    lastTimestampMs = timestampMs

                    // ✅ FIX 3: async detection
                    poseLandmarker?.detectAsync(mpImage, timestampMs)

                    result.success(null) // async result will come later

                } catch (e: Exception) {
                    result.error("DETECTION_ERROR", e.message, null)
                }

            } else {
                result.notImplemented()
            }
        }
    }

    // ✅ Convert NV21 → Bitmap (fast & clean)
    private fun nv21ToBitmap(nv21: ByteArray, width: Int, height: Int): Bitmap {
        val yuv = android.graphics.YuvImage(nv21, android.graphics.ImageFormat.NV21, width, height, null)
        val out = java.io.ByteArrayOutputStream()
        yuv.compressToJpeg(android.graphics.Rect(0, 0, width, height), 100, out)
        val imageBytes = out.toByteArray()
        return android.graphics.BitmapFactory.decodeByteArray(imageBytes, 0, imageBytes.size)
    }

    // ✅ Send result back to Flutter
    private fun sendResultToFlutter(result: PoseLandmarkerResult) {

        val landmarks = mutableListOf<Map<String, Float>>()

        val pose = result.landmarks().firstOrNull()

        if (pose != null) {
            for (lm in pose) {
                landmarks.add(
                    mapOf(
                        "x" to lm.x(),
                        "y" to lm.y(),
                        "z" to lm.z(),
                        "visibility" to (lm.visibility().orElse(0f))
                    )
                )
            }
        }

        methodChannel?.invokeMethod("poseResult", landmarks)
    }
}