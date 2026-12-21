package app.mutation.mutation

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    private val requestSavePng = 7942
    private var pending: Pair<ByteArray, MethodChannel.Result>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.mutation/png")
            .setMethodCallHandler { call, result ->
                if (call.method != "save") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val bytes = call.argument<ByteArray>("bytes")
                if (bytes == null || bytes.isEmpty() || pending != null) {
                    result.error("UNAVAILABLE", "Export indisponible.", null)
                    return@setMethodCallHandler
                }
                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "image/png"
                    putExtra(Intent.EXTRA_TITLE, call.argument<String>("filename") ?: "mutation.png")
                }
                pending = bytes to result
                try {
                    startActivityForResult(intent, requestSavePng)
                } catch (_: Exception) {
                    pending = null
                    result.error("PICKER", "Sélecteur de fichiers indisponible.", null)
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != requestSavePng) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val (bytes, result) = pending ?: return
        pending = null
        val target = data?.data
        if (resultCode != Activity.RESULT_OK || target == null) {
            result.success(false)
            return
        }
        thread(name = "mutation-png") {
            try {
                checkNotNull(contentResolver.openOutputStream(target, "wt")).use { it.write(bytes) }
                runOnUiThread { result.success(true) }
            } catch (_: Exception) {
                runOnUiThread { result.error("WRITE", "Écriture du PNG impossible.", null) }
            }
        }
    }
}
