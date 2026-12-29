package cn.symplatt.archievent

import android.content.Context
import android.graphics.BitmapFactory
import android.net.Uri
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.InputStream
import java.io.OutputStream
import java.security.MessageDigest
import java.util.zip.CRC32
import java.util.zip.CheckedInputStream
import java.util.zip.ZipEntry
import java.util.zip.ZipFile
import java.util.zip.ZipOutputStream

private const val MANIFEST = "archive.json"
private const val MB = 1024L * 1024
private const val IMAGE_LIMIT = 128 * MB
private const val DATA_LIMIT = 32 * MB
private val imageName = Regex("[0-9a-f]{64}\\.img")

private fun JSONObject.images(): Set<String> = buildSet {
    val entries = getJSONArray("entries")
    for (i in 0 until entries.length()) {
        val file = entries.getJSONObject(i).optString("image", "")
        if (file.isNotEmpty()) {
            require(imageName.matches(file))
            add(file)
        }
    }
}

private fun InputStream.transfer(out: OutputStream, limit: Long, digest: MessageDigest? = null) {
    val buffer = ByteArray(64 * 1024)
    var total = 0L
    while (true) {
        val count = read(buffer)
        if (count < 0) break
        total += count
        require(total <= limit)
        digest?.update(buffer, 0, count)
        out.write(buffer, 0, count)
    }
}

private fun MessageDigest.filename() = digest().joinToString("") { "%02x".format(it) } + ".img"

internal class ArchiveFiles(context: Context) {
    private val db = ArchiveDatabase(context)
    private val resolver = context.contentResolver
    private val images = File(context.filesDir, "images").apply { check(isDirectory || mkdir()) }
    private val previous = File(context.filesDir, "previous.zip")
    private val staging = File(context.cacheDir, "incoming.zip")
    private var pending: String? = null

    fun load(): Map<String, Any> {
        discard()
        val data = db.snapshot()
        val used = data.images()
        // 未保存的选图和异常中断产生的临时文件，在下次正常读库后再清理。
        images.listFiles()?.filter { it.name !in used }?.forEach { it.delete() }
        return mapOf("directory" to images.absolutePath, "data" to data.toString(),
            "previous" to previous.isFile)
    }

    fun write(changes: String, tags: List<String>?, removed: List<String>, obsolete: List<String>,
              lastWatch: String?) {
        val entries = JSONArray(changes)
        val names = JSONObject().put("entries", entries).images()
        require(names.all { File(images, it).isFile })
        db.write(entries, tags?.let { JSONArray(it) }, removed, lastWatch = lastWatch)
        obsolete.filter { imageName.matches(it) }.forEach { File(images, it).delete() }
    }

    private fun validateImage(file: File) {
        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(file.path, options)
        require(options.outWidth > 0 && options.outHeight > 0)
        options.inJustDecodeBounds = false
        options.inSampleSize = 1
        while (maxOf(options.outWidth, options.outHeight) / options.inSampleSize > 512) {
            options.inSampleSize *= 2
        }
        checkNotNull(BitmapFactory.decodeFile(file.path, options)).recycle()
    }

    private fun storeImage(input: InputStream, expected: String? = null): String {
        val file = File.createTempFile("cover", ".tmp", images)
        try {
            val digest = MessageDigest.getInstance("SHA-256")
            file.outputStream().use { input.transfer(it, IMAGE_LIMIT, digest) }
            val name = digest.filename()
            require(expected == null || name == expected)
            validateImage(file)
            check(file.renameTo(File(images, name)))
            return name
        } finally {
            file.delete()
        }
    }

    fun pickImage(uri: Uri) = checkNotNull(resolver.openInputStream(uri)).use { storeImage(it) }

    private fun pack(data: JSONObject, out: OutputStream) {
        ZipOutputStream(out.buffered()).use { zip ->
            val manifest = data.toString().toByteArray()
            require(manifest.size <= DATA_LIMIT)
            zip.putNextEntry(ZipEntry(MANIFEST))
            zip.write(manifest)
            zip.closeEntry()
            zip.setLevel(0)
            for (name in data.images()) {
                zip.putNextEntry(ZipEntry("images/" + name))
                val digest = MessageDigest.getInstance("SHA-256")
                File(images, name).inputStream().use { it.transfer(zip, IMAGE_LIMIT, digest) }
                check(digest.filename() == name)
                zip.closeEntry()
            }
        }
    }

    fun export(uri: Uri, old: Boolean) {
        checkNotNull(resolver.openOutputStream(uri, "wt")).use { out ->
            if (old) previous.inputStream().use { it.copyTo(out) } else pack(db.snapshot(), out)
        }
    }

    // 只读取清单指定的散列文件，不用 ZIP 内的路径在文件系统上直接解压。
    private fun inspect(file: File, stageImages: Boolean): String {
        ZipFile(file).use { zip ->
            val entry = checkNotNull(zip.getEntry(MANIFEST))
            require(entry.size in 1..DATA_LIMIT)
            val bytes = ByteArrayOutputStream()
            CheckedInputStream(zip.getInputStream(entry), CRC32()).use { input ->
                input.transfer(bytes, DATA_LIMIT)
                require(input.checksum.value == entry.crc)
            }
            val source = bytes.toByteArray().decodeToString(throwOnInvalidSequence = true)
            val data = JSONObject(source)
            require(data.getString("app") == "ArchievEnt" && data.getInt("schema") == 1)
            val expected = data.images()
            require(zip.size() == expected.size + 1)
            for (name in expected) {
                val image = checkNotNull(zip.getEntry("images/" + name))
                require(image.size in 1..IMAGE_LIMIT)
                if (stageImages) {
                    zip.getInputStream(image).use { storeImage(it, name) }
                }
            }
            return source
        }
    }

    fun prepare(uri: Uri): String {
        discard()
        try {
            checkNotNull(resolver.openInputStream(uri)).use { input ->
                staging.outputStream().use { input.transfer(it, staging.usableSpace / 2) }
            }
            return inspect(staging, true).also { pending = it }
        } finally {
            staging.delete()
            if (pending == null) clean(db.snapshot())
        }
    }

    private fun clean(data: JSONObject) {
        val keep = data.images()
        images.listFiles()?.filter { it.name !in keep }?.forEach { it.delete() }
    }

    fun discard() {
        staging.delete()
        if (pending != null) clean(db.snapshot())
        pending = null
    }

    fun restore(): Boolean {
        val next = JSONObject(checkNotNull(pending))
        require(next.images().all { File(images, it).isFile })
        val old = db.snapshot()
        if (old.getJSONArray("entries").length() > 0 || old.getJSONArray("tags").length() > 0 ||
            old.has("lastWatch")) {
            val copy = File(previous.parentFile, "previous.tmp")
            try {
                copy.outputStream().use { pack(old, it) }
                check(inspect(copy, false) == old.toString())
                check(copy.renameTo(previous))
            } finally {
                copy.delete()
            }
        }
        db.write(next.getJSONArray("entries"), next.getJSONArray("tags"), replaceAll = true,
            lastWatch = if (next.has("lastWatch")) next.getString("lastWatch") else null)
        pending = null
        clean(next)
        Log.i("ArchievEnt", "Archive restored")
        return previous.isFile
    }
}
