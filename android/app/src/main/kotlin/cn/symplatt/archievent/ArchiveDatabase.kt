package cn.symplatt.archievent

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import org.json.JSONArray
import org.json.JSONObject

// 平台层只拆出需要独立保存的进度、标签和主键，其他字段遵循同一份档案格式。
// SQLite 行号决定档案顺序。更新原行不让批量移除标签打乱各分类。
internal class ArchiveDatabase(context: Context) :
    SQLiteOpenHelper(context, "archive.db", null, 2) {
    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL("CREATE TABLE entries (id TEXT PRIMARY KEY, body TEXT NOT NULL, progress CHAR(100))")
        db.execSQL("CREATE TABLE tags (name TEXT PRIMARY KEY)")
        createPreferences(db)
    }

    private fun createPreferences(db: SQLiteDatabase) {
        db.execSQL("CREATE TABLE preferences (id INTEGER PRIMARY KEY CHECK(id=1), lastWatch TEXT NOT NULL)")
    }

    override fun onUpgrade(db: SQLiteDatabase, old: Int, new: Int) {
        check(old == 1 && new == 2)
        createPreferences(db)
    }

    fun snapshot(): JSONObject {
        val db = readableDatabase
        val entries = JSONArray()
        db.rawQuery("SELECT body,progress FROM entries ORDER BY rowid DESC", null).use { c ->
            while (c.moveToNext()) {
                val row = JSONObject(c.getString(0))
                if (!c.isNull(1)) row.put("progress", c.getString(1))
                entries.put(row)
            }
        }
        val tags = JSONArray()
        db.rawQuery("SELECT name FROM tags ORDER BY rowid", null).use { c ->
            while (c.moveToNext()) tags.put(c.getString(0))
        }
        val data = JSONObject().put("app", "ArchievEnt").put("schema", 1)
            .put("entries", entries).put("tags", tags)
        db.rawQuery("SELECT lastWatch FROM preferences WHERE id=1", null).use { c ->
            if (c.moveToFirst()) data.put("lastWatch", c.getString(0))
        }
        return data
    }

    fun write(
        entries: JSONArray, tags: JSONArray?, remove: List<String> = emptyList(),
        replaceAll: Boolean = false, lastWatch: String? = null
    ) {
        val db = writableDatabase
        db.beginTransaction()
        try {
            if (replaceAll) {
                db.delete("entries", null, null)
                db.delete("preferences", null, null)
            }
            if (lastWatch != null) {
                db.execSQL("INSERT OR REPLACE INTO preferences (id,lastWatch) VALUES (1,?)", arrayOf(lastWatch))
            }
            for (id in remove) db.delete("entries", "id=?", arrayOf(id))
            for (i in entries.length() - 1 downTo 0) {
                val entry = entries.getJSONObject(i)
                val id = entry.getString("id")
                val values = ContentValues().apply {
                    put("id", id)
                    if (entry.has("progress")) put("progress", entry.remove("progress") as String)
                    val body = entry.toString()
                    // 保持一条记录可以放入 Android 的 CursorWindow，超大记录整体拒绝。
                    require(body.toByteArray().size <= 1024 * 1024)
                    put("body", body)
                }
                if (db.update("entries", values, "id=?", arrayOf(id)) == 0) {
                    db.insertOrThrow("entries", null, values)
                }
            }
            if (tags != null) {
                db.delete("tags", null, null)
                for (i in 0 until tags.length()) {
                    db.insertOrThrow("tags", null, ContentValues().apply { put("name", tags.getString(i)) })
                }
            }
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
    }
}
