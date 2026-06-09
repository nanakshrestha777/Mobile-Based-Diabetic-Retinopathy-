package com.example.camera_gallery_app

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.io.ByteArrayOutputStream
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import ai.onnxruntime.OnnxTensor
import org.json.JSONObject

import java.nio.FloatBuffer
class MainActivity : FlutterActivity() {
	private val CHANNEL = "onnx_inference"
	private val imageSize = 512
	private val gridSize = 8
	private val threshold = 0.4f
	private val ortEnvironment by lazy { OrtEnvironment.getEnvironment() }
	private val ortSession by lazy { createSession() }
	private val inputName by lazy { ortSession.inputNames.iterator().next() }
	private val camWeights by lazy { loadCamWeights(this, "assets/models/cam_weights.json") }

	override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
		super.configureFlutterEngine(flutterEngine)
		MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
			if (call.method == "runOnnxModel") {
				val imageBytes = call.argument<ByteArray>("imageBytes")
				if (imageBytes != null) {
					try {
						val output = runOnnxModel(imageBytes)
						result.success(output)
					} catch (e: Exception) {
						result.error(
							"ONNX_ERROR",
							"${e::class.java.simpleName}: ${e.message}",
							null,
						)
					}
				} else {
					result.error("INVALID_INPUT", "Image bytes missing", null)
				}
			} else {
				result.notImplemented()
			}
		}
	}

	private fun assetFilePath(context: Context, assetName: String): String {
		val file = File(context.filesDir, assetName.substringAfterLast("/"))

		if (file.exists() && file.length() > 0) {
			return file.absolutePath
		}

		val flutterAssetName = "flutter_assets/$assetName"
		val inputStream = try {
			context.assets.open(flutterAssetName)
		} catch (_: Exception) {
			context.assets.open(assetName)
		}

		inputStream.use { stream ->
			FileOutputStream(file).use { outputStream ->
				stream.copyTo(outputStream)
			}
		}

		return file.absolutePath
	}

	private fun readAssetText(context: Context, assetName: String): String {
		return try {
			context.assets.open("flutter_assets/$assetName").bufferedReader().use { it.readText() }
		} catch (_: Exception) {
			context.assets.open(assetName).bufferedReader().use { it.readText() }
		}
	}



	private fun createSession(): OrtSession {
		val modelPath = assetFilePath(this, "assets/models/dr_model.onnx")

		android.util.Log.d("ONNX", "Model path = $modelPath")
		android.util.Log.d("ONNX", "File exists = ${File(modelPath).exists()}")

		return ortEnvironment.createSession(
			modelPath,
			OrtSession.SessionOptions()
		)
	}

	private data class InferenceOverlay(
		val overlayBytes: ByteArray,
		val detectedRegion: String,
		val explanationSummary: String,
	)

	private fun runOnnxModel(imageBytes: ByteArray): Map<String, Any> {
		val originalBitmap = BitmapFactory.decodeByteArray(imageBytes, 0, imageBytes.size)
			?: throw IllegalArgumentException("Unable to decode image bytes")

		val resizedBitmap = Bitmap.createScaledBitmap(originalBitmap, imageSize, imageSize, true)
		val inputArray = bitmapToCHWFloatArray(resizedBitmap)
		val floatBuffer = FloatBuffer.wrap(inputArray)
		val inputTensor = OnnxTensor.createTensor(ortEnvironment, floatBuffer, longArrayOf(1, 3, imageSize.toLong(), imageSize.toLong()))

		val output = ortSession.run(mapOf(inputName to inputTensor))
		val outputTensor = output[0].value as Array<FloatArray>
		val probability = outputTensor[0][0].toDouble()
		val prediction = if (probability > threshold) 1 else 0

		val overlay = try {
			val featureMap = output[1].value as Array<Array<Array<FloatArray>>>
			buildGradCamHeatmap(resizedBitmap, featureMap, camWeights)
		} catch (_: Exception) {
			buildFallbackHeatmap(resizedBitmap)
		}
		return mapOf(
			"probability" to probability,
			"prediction" to prediction,
			"label" to if (prediction == 1) "DR Detected" else "Healthy",
			"overlayBytes" to overlay.overlayBytes,
			"detectedRegion" to overlay.detectedRegion,
			"explanationSummary" to overlay.explanationSummary,
		)
	}

	private fun bitmapToCHWFloatArray(bitmap: Bitmap): FloatArray {
		val width = bitmap.width
		val height = bitmap.height
		val pixels = IntArray(width * height)
		bitmap.getPixels(pixels, 0, width, 0, 0, width, height)
		val input = FloatArray(3 * width * height)
		for (y in 0 until height) {
			for (x in 0 until width) {
				val pixel = pixels[y * width + x]
				val r = Color.red(pixel) / 255.0f
				val g = Color.green(pixel) / 255.0f
				val b = Color.blue(pixel) / 255.0f
				val index = y * width + x
				input[index] = r
				input[width * height + index] = g
				input[2 * width * height + index] = b
			}
		}
		return input
	}

	private fun buildGradCamHeatmap(
		bitmap: Bitmap,
		featureMap: Array<Array<Array<FloatArray>>>,
		classifierWeights: FloatArray,
	): InferenceOverlay {
		val width = bitmap.width
		val height = bitmap.height
		val channels = featureMap[0].size
		val featureHeight = featureMap[0][0].size
		val featureWidth = featureMap[0][0][0].size
		val heatmap = Array(featureHeight) { FloatArray(featureWidth) }

		var peakRow = 0
		var peakCol = 0
		var peakScore = -1.0f

		for (row in 0 until featureHeight) {
			for (col in 0 until featureWidth) {
				var score = 0.0f
				val usableChannels = minOf(channels, classifierWeights.size)
				for (channel in 0 until usableChannels) {
					score += classifierWeights[channel] * featureMap[0][channel][row][col]
				}
				if (score < 0.0f) {
					score = 0.0f
				}
				heatmap[row][col] = score
				if (score > peakScore) {
					peakScore = score
					peakRow = row
					peakCol = col
				}
			}
		}

		val detectedRegion = regionLabelFromCell(peakCol, peakRow, featureWidth, featureHeight)
		val maxScore = heatmap.maxOf { row -> row.maxOrNull() ?: 0.0f }.coerceAtLeast(1e-6f)
		val overlay = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
		val canvas = Canvas(overlay)
		canvas.drawColor(Color.BLACK)

		for (y in 0 until height) {
			val heatY = minOf(featureHeight - 1, y * featureHeight / height)
			for (x in 0 until width) {
				val heatX = minOf(featureWidth - 1, x * featureWidth / width)
				val normalized = (heatmap[heatY][heatX] / maxScore).coerceIn(0.0f, 1.0f)
				val heatColor = gradCamColor(normalized)
				overlay.setPixel(x, y, heatColor)
			}
		}

		val stream = ByteArrayOutputStream()
		overlay.compress(Bitmap.CompressFormat.PNG, 100, stream)
		return InferenceOverlay(
			overlayBytes = stream.toByteArray(),
			detectedRegion = detectedRegion,
			explanationSummary = "Heatmap highlights the $detectedRegion.",
		)
	}

	private fun buildFallbackHeatmap(bitmap: Bitmap): InferenceOverlay {
		val width = bitmap.width
		val height = bitmap.height
		val pixels = IntArray(width * height)
		bitmap.getPixels(pixels, 0, width, 0, 0, width, height)

		val scores = Array(gridSize) { FloatArray(gridSize) }
		val counts = Array(gridSize) { IntArray(gridSize) }
		val centerX = width / 2.0f
		val centerY = height / 2.0f
		val radius = (minOf(width, height) * 0.42f)
		val radiusSquared = radius * radius

		for (y in 0 until height) {
			val row = minOf(gridSize - 1, y * gridSize / height)
			for (x in 0 until width) {
				val col = minOf(gridSize - 1, x * gridSize / width)
				val dx = x - centerX
				val dy = y - centerY
				if ((dx * dx) + (dy * dy) > radiusSquared) continue
				val pixel = pixels[y * width + x]
				val luminance = (0.299f * Color.red(pixel)) + (0.587f * Color.green(pixel)) + (0.114f * Color.blue(pixel))
				val darkness = 1.0f - (luminance / 255.0f)
				scores[row][col] += darkness
				counts[row][col]++
			}
		}

		var peakRow = 0
		var peakCol = 0
		var peakScore = -1.0f
		for (row in 0 until gridSize) {
			for (col in 0 until gridSize) {
				val count = counts[row][col].coerceAtLeast(1)
				val value = scores[row][col] / count
				if (value > peakScore) {
					peakScore = value
					peakRow = row
					peakCol = col
				}
			}
		}

		val detectedRegion = regionLabelFromCell(peakCol, peakRow, gridSize, gridSize)
		val overlay = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
		val canvas = Canvas(overlay)
		canvas.drawColor(Color.BLACK)
		val cellWidth = width.toFloat() / gridSize
		val cellHeight = height.toFloat() / gridSize
		val left = peakCol * cellWidth
		val top = peakRow * cellHeight
		val rect = RectF(left, top, left + cellWidth, top + cellHeight)
		val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
			style = Paint.Style.FILL
			color = Color.argb(220, 255, 0, 0)
		}
		canvas.drawRoundRect(rect, 20f, 20f, fillPaint)

		val stream = ByteArrayOutputStream()
		overlay.compress(Bitmap.CompressFormat.PNG, 100, stream)
		return InferenceOverlay(
			overlayBytes = stream.toByteArray(),
			detectedRegion = detectedRegion,
			explanationSummary = "Heatmap highlights the $detectedRegion.",
		)
	}

	private fun loadCamWeights(context: Context, className: String): FloatArray {
		val jsonStr = context.assets.open("assets/models/cam_weights.json")
			.bufferedReader().use { it.readText() }
		val json = JSONObject(jsonStr)
		val arr = json.getJSONArray(className)
		return FloatArray(arr.length()) { i -> arr.getDouble(i).toFloat() }
	}

	private fun gradCamColor(normalized: Float): Int {
		val hue = (240.0f * (1.0f - normalized)).coerceIn(0.0f, 240.0f)
		return Color.HSVToColor(floatArrayOf(hue, 1.0f, normalized.coerceAtLeast(0.15f)))
	}

	private fun regionLabelFromCell(col: Int, row: Int, cols: Int, rows: Int): String {
		val vertical = when {
			row < rows / 3 -> "upper"
			row >= (rows * 2) / 3 -> "lower"
			else -> "central"
		}
		val horizontal = when {
			col < cols / 3 -> "left"
			col >= (cols * 2) / 3 -> "right"
			else -> "central"
		}
		return when {
			vertical == "central" && horizontal == "central" -> "central retina"
			vertical == "central" -> "$horizontal retina"
			horizontal == "central" -> "$vertical retina"
			else -> "$vertical-$horizontal retinal quadrant"
		}
	}
}
