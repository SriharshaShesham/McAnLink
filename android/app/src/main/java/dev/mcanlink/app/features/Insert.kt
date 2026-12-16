package dev.mcanlink.app.features

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.net.Uri
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.result.IntentSenderRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.unit.dp
import androidx.core.content.FileProvider
import com.google.mlkit.vision.documentscanner.GmsDocumentScannerOptions
import com.google.mlkit.vision.documentscanner.GmsDocumentScanning
import com.google.mlkit.vision.documentscanner.GmsDocumentScanningResult
import dev.mcanlink.app.service.Channels
import dev.mcanlink.app.ui.DisplayStyle
import dev.mcanlink.app.ui.McAnLinkTheme
import dev.mcanlink.app.ui.OutlineButton
import dev.mcanlink.app.ui.Peacock
import dev.mcanlink.app.ui.PrimaryButton
import dev.mcanlink.app.ui.SubtitleStyle
import org.json.JSONObject
import java.io.File

/**
 * "Insert from phone": the Mac asks for a photo, a document scan or a
 * sketch; the phone opens the right tool and sends the result back with
 * purpose "insert" so the Mac can put it on the pasteboard.
 */
object InsertFeature {
    const val EXTRA_KIND = "kind"
    const val EXTRA_REQUEST = "request_id"

    fun request(context: Context, body: JSONObject) {
        val kind = body.optString("kind", "photo")
        val requestId = body.optString("request_id")
        val intent = Intent(context, InsertActivity::class.java)
            .putExtra(EXTRA_KIND, kind).putExtra(EXTRA_REQUEST, requestId)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        runCatching { context.startActivity(intent) }
        val pending = PendingIntent.getActivity(context, 65, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val what = when (kind) { "document" -> "a document scan"; "sketch" -> "a sketch"; else -> "a photo" }
        notifyUser(context, 65, "Your Mac asked for $what", "Tap to open", pending, Channels.ALERTS)
    }

    fun cancelled(requestId: String) =
        broadcast("insert_result", JSONObject().put("request_id", requestId).put("cancelled", true))
}

class InsertActivity : ComponentActivity() {
    private lateinit var requestId: String
    private var photoUri: Uri? = null

    private val takePhoto = registerForActivityResult(ActivityResultContracts.TakePicture()) { ok ->
        val uri = photoUri
        if (ok && uri != null) TransferFeature.sendUri(this, uri, "insert", requestId = requestId, nameOverride = "Photo from phone.jpg")
        else InsertFeature.cancelled(requestId)
        finish()
    }

    private val scan = registerForActivityResult(ActivityResultContracts.StartIntentSenderForResult()) { result ->
        val pdf = GmsDocumentScanningResult.fromActivityResultIntent(result.data)?.pdf?.uri
        if (pdf != null) TransferFeature.sendUri(this, pdf, "insert", requestId = requestId, nameOverride = "Scan from phone.pdf")
        else InsertFeature.cancelled(requestId)
        finish()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        getSystemService(android.app.NotificationManager::class.java).cancel(65)
        requestId = intent.getStringExtra(InsertFeature.EXTRA_REQUEST).orEmpty()
        val kind = intent.getStringExtra(InsertFeature.EXTRA_KIND) ?: "photo"
        // The camera app can push us out of memory; keep where the photo goes.
        if (savedInstanceState != null) {
            photoUri = savedInstanceState.getString("photo_uri")?.let(Uri::parse)
            return
        }
        when (kind) {
            "document" -> startScan()
            "sketch" -> setContent { McAnLinkTheme { SketchPad(onDone = ::sendSketch, onCancel = { InsertFeature.cancelled(requestId); finish() }) } }
            else -> startPhoto()
        }
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        photoUri?.let { outState.putString("photo_uri", it.toString()) }
    }

    private fun startPhoto() {
        val file = File(cacheDir, "insert").apply { mkdirs() }.let { File(it, "photo-${System.currentTimeMillis()}.jpg") }
        val uri = FileProvider.getUriForFile(this, "$packageName.files", file)
        photoUri = uri
        takePhoto.launch(uri)
    }

    private fun startScan() {
        val options = GmsDocumentScannerOptions.Builder()
            .setGalleryImportAllowed(true)
            .setPageLimit(20)
            .setResultFormats(GmsDocumentScannerOptions.RESULT_FORMAT_PDF)
            .setScannerMode(GmsDocumentScannerOptions.SCANNER_MODE_FULL)
            .build()
        GmsDocumentScanning.getClient(options).getStartScanIntent(this)
            .addOnSuccessListener { sender -> scan.launch(IntentSenderRequest.Builder(sender).build()) }
            .addOnFailureListener {
                // No Google Play services scanner: fall back to a plain photo.
                startPhoto()
            }
    }

    private fun sendSketch(strokes: List<List<Offset>>, width: Int, height: Int) {
        val bitmap = Bitmap.createBitmap(width.coerceAtLeast(1), height.coerceAtLeast(1), Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        canvas.drawColor(android.graphics.Color.WHITE)
        val paint = Paint().apply {
            color = android.graphics.Color.rgb(11, 61, 99); strokeWidth = 8f; style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND; strokeJoin = Paint.Join.ROUND; isAntiAlias = true
        }
        strokes.forEach { s -> s.zipWithNext { a, b -> canvas.drawLine(a.x, a.y, b.x, b.y, paint) } }
        val file = File(cacheDir, "insert").apply { mkdirs() }.let { File(it, "sketch-${System.currentTimeMillis()}.png") }
        file.outputStream().use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }
        TransferFeature.sendUri(this, FileProvider.getUriForFile(this, "$packageName.files", file), "insert", requestId = requestId, nameOverride = "Sketch from phone.png")
        finish()
    }
}

@androidx.compose.runtime.Composable
private fun SketchPad(onDone: (List<List<Offset>>, Int, Int) -> Unit, onCancel: () -> Unit) {
    val strokes = remember { mutableStateListOf<List<Offset>>() }
    val current = remember { mutableStateListOf<Offset>() }
    var size = remember { intArrayOf(0, 0) }
    Column(
        Modifier.fillMaxSize().background(Peacock.groundBrush).safeDrawingPadding().padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Text("Sketch for your Mac", style = DisplayStyle.copy(fontSize = androidx.compose.ui.unit.TextUnit(24f, androidx.compose.ui.unit.TextUnitType.Sp)))
        Text("Draw with your finger, then send it", style = SubtitleStyle)
        Box(
            Modifier.weight(1f).fillMaxWidth().clip(RoundedCornerShape(18.dp)).background(Color.White)
                .pointerInput(Unit) {
                    size = intArrayOf(this.size.width, this.size.height)
                    detectDragGestures(
                        onDragStart = { current.clear(); current.add(it) },
                        onDrag = { change, _ -> current.add(change.position) },
                        onDragEnd = { strokes.add(current.toList()); current.clear() }
                    )
                }
        ) {
            Canvas(Modifier.fillMaxSize()) {
                (strokes + listOf(current.toList())).forEach { s ->
                    s.zipWithNext { a, b -> drawLine(Peacock.Blue, a, b, strokeWidth = 8f, cap = StrokeCap.Round) }
                }
                drawRect(Peacock.Gold, style = Stroke(width = 2f))
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            OutlineButton("Cancel", Modifier.weight(1f), onClick = onCancel)
            OutlineButton("Clear", Modifier.weight(1f), onClick = { strokes.clear() })
            PrimaryButton("Send", Modifier.weight(1f)) { onDone(strokes.toList(), size[0], size[1]) }
        }
    }
}
