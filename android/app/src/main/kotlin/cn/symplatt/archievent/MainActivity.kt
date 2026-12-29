package cn.symplatt.archievent

import android.content.Intent
import android.net.Uri
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val io = Executors.newSingleThreadExecutor()
    private val archive by lazy { ArchiveFiles(applicationContext) }
    private var active: Pair<MethodCall, MethodChannel.Result>? = null

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "cn.symplatt.archievent/archive")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "load" -> runIo(call, result) { archive.load() }
                        "write" -> runIo(call, result) {
                            archive.write(call.argument<String>("changes")!!, call.argument("tags"),
                                call.argument<List<String>>("remove")!!, call.argument<List<String>>("obsolete")!!,
                                call.argument<String>("lastWatch"))
                            null
                        }
                        "openLink" -> {
                            val uri = Uri.parse(call.arguments as String)
                            require(uri.scheme?.lowercase() in setOf("http", "https") && uri.host != null)
                            startActivity(Intent(Intent.ACTION_VIEW, uri).addCategory(Intent.CATEGORY_BROWSABLE))
                            result.success(null)
                        }
                        "pickImage", "export", "import" -> choose(call, result)
                        "discard" -> runIo(call, result) { archive.discard(); null }
                        "restore" -> runIo(call, result) { archive.restore() }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    report(call, result, e)
                }
            }
    }

    private fun report(call: MethodCall, result: MethodChannel.Result, error: Exception) {
        Log.w("ArchievEnt", call.method + " failed: " + error.javaClass.simpleName)
        result.error(call.method, "操作未完成", null)
    }

    private fun runIo(call: MethodCall, result: MethodChannel.Result, action: () -> Any?) {
        io.execute {
            try {
                val value = action()
                Log.i("ArchievEnt", call.method + " completed")
                runOnUiThread { result.success(value) }
            } catch (e: Exception) {
                runOnUiThread { report(call, result, e) }
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun choose(call: MethodCall, result: MethodChannel.Result) {
        check(active == null)
        val save = call.method == "export"
        val intent = Intent(if (save) Intent.ACTION_CREATE_DOCUMENT else Intent.ACTION_OPEN_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
        intent.type = when (call.method) {
            "pickImage" -> "image/*"
            "export" -> "application/zip"
            else -> "*/*" // 一些文件管理器不会标注 ZIP 的 MIME 类型。
        }
        if (save) {
            val time = SimpleDateFormat("yyyyMMdd-HHmmss", Locale.US).format(Date())
            val prefix = if (call.arguments == true) "ArchievEnt-before-" else "ArchievEnt-"
            intent.putExtra(Intent.EXTRA_TITLE, prefix + time + ".zip")
        }
        startActivityForResult(intent, 401)
        active = call to result
    }

    @Deprecated("Android activity result callback")
    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != 401 || active == null) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val (call, result) = active!!
        active = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        runIo(call, result) {
            require(uri.scheme == "content")
            when (call.method) {
                "pickImage" -> archive.pickImage(uri)
                "import" -> archive.prepare(uri)
                else -> { archive.export(uri, call.arguments == true); true }
            }
        }
    }

    override fun onDestroy() {
        io.shutdown()
        super.onDestroy()
    }
}
