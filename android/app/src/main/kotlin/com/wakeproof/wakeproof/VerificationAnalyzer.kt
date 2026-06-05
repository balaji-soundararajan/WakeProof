package com.wakeproof.wakeproof

import android.content.Context
import android.net.Uri
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.face.Face
import com.google.mlkit.vision.face.FaceDetection
import com.google.mlkit.vision.face.FaceDetectorOptions
import io.flutter.plugin.common.MethodChannel
import java.io.File

class VerificationAnalyzer(context: Context) {
    private val detector = FaceDetection.getClient(
        FaceDetectorOptions.Builder()
            .setClassificationMode(FaceDetectorOptions.CLASSIFICATION_MODE_ALL)
            .setPerformanceMode(FaceDetectorOptions.PERFORMANCE_MODE_FAST)
            .enableTracking()
            .build(),
    )

    private val applicationContext = context.applicationContext

    // ── Blink state machine ──────────────────────────────────────────────────
    //
    // ML Kit's eyeOpenProbability is already well-calibrated, so we keep the
    // probability thresholds and just add the same improvements made on iOS:
    //
    //   closed  < EAR_CLOSED (0.35)  → eye is definitely closed
    //   open    > EAR_OPEN   (0.55)  → eye is definitely open
    //   between 0.35 – 0.55          → dead zone: hold state, do not flip
    //
    // We also require CLOSED_FRAMES_REQUIRED consecutive closed-eye frames
    // before setting sawClosedEyes, preventing false triggers from a single
    // blurry or occluded frame.

    private val earClosed = 0.35f
    private val earOpen   = 0.55f
    private val closedFramesRequired = 2

    private var closedFrameCount = 0
    private var sawClosedEyes = false

    fun startSession() {
        closedFrameCount = 0
        sawClosedEyes = false
    }

    fun resetSession() {
        closedFrameCount = 0
        sawClosedEyes = false
    }

    fun dispose() {
        detector.close()
    }

    fun analyze(imagePath: String, result: MethodChannel.Result) {
        val image = InputImage.fromFilePath(applicationContext, Uri.fromFile(File(imagePath)))
        detector.process(image)
            .addOnSuccessListener { faces ->
                result.success(toResultMap(faces.firstOrNull()))
            }
            .addOnFailureListener { error ->
                result.success(
                    mapOf(
                        "phase"         to "failed",
                        "faceDetected"  to false,
                        "eyesOpen"      to false,
                        "eyesClosed"    to false,
                        "blinkDetected" to false,
                        "failureReason" to (error.message ?: "Verification failed."),
                    ),
                )
            }
    }

    private fun toResultMap(face: Face?): Map<String, Any?> {
        if (face == null) {
            // No face in frame — reset the closed-eye counter so a fresh
            // detection starts cleanly when the face re-enters the frame.
            closedFrameCount = 0
            return mapOf(
                "phase"         to "faceMissing",
                "faceDetected"  to false,
                "eyesOpen"      to false,
                "eyesClosed"    to false,
                "blinkDetected" to false,
                "failureReason" to "Face not detected.",
            )
        }

        // ML Kit reports independent probabilities per eye.
        // Use the minimum so both eyes must be open to confirm "open",
        // and the maximum so either eye closing can trigger "closed".
        val leftProb  = face.leftEyeOpenProbability  ?: 0f
        val rightProb = face.rightEyeOpenProbability ?: 0f

        val eyesOpen   = leftProb  > earOpen  && rightProb > earOpen
        val eyesClosed = leftProb  < earClosed && rightProb < earClosed
        // Values between earClosed and earOpen → dead zone: hold current state.

        // Require consecutive closed frames before committing to sawClosedEyes.
        if (eyesClosed) {
            closedFrameCount++
            if (closedFrameCount >= closedFramesRequired) {
                sawClosedEyes = true
            }
        } else if (eyesOpen) {
            // Eyes clearly open — reset the consecutive counter but keep
            // sawClosedEyes so the next open frame can confirm the blink.
            closedFrameCount = 0
        }
        // In the dead zone we leave both closedFrameCount and sawClosedEyes
        // unchanged, preventing a partial squint from breaking the sequence.

        val blinkDetected = sawClosedEyes && eyesOpen
        if (blinkDetected) {
            sawClosedEyes = false
            closedFrameCount = 0
        }

        val phase = if (blinkDetected) "passed" else "blinkPrompt"

        return mapOf(
            "phase"         to phase,
            "faceDetected"  to true,
            "eyesOpen"      to eyesOpen,
            "eyesClosed"    to sawClosedEyes,
            "blinkDetected" to blinkDetected,
            "failureReason" to null,
        )
    }
}
