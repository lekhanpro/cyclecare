package com.lekhanpro.cyclecare.widget

import android.app.KeyguardManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * What was tapped on the home screen and is not in the records yet.
 *
 * The records are encrypted and have one writer, the running app. So a tap is
 * kept here, encrypted with a key of this phone's key store, and the app files
 * it the next time it is open. Two small files:
 *
 *  - quick_log.bin: taps waiting to be filed, by day.
 *  - quick_marks.bin: which of the widget's choices are recorded for one day, so
 *    the widget can tick them.
 *
 * Both are in the app's files folder, which erasing everything empties.
 */
object QuickLogStore {
    private const val WAITING = "quick_log.bin"
    private const val MARKS = "quick_marks.bin"
    private const val KEY = "cyclecare_quick_log"
    private const val IV = 12

    /** Day to the ids tapped on it. */
    fun waiting(context: Context): Map<String, List<String>> {
        val json = load(context, WAITING) ?: return emptyMap()
        return json.keys().asSequence().associateWith { strings(json.optJSONArray(it)) }
    }

    /** What the records already say for [day], as far as the app told us. */
    fun marks(context: Context, day: String): Set<String> {
        val json = load(context, MARKS) ?: return emptySet()
        return if (json.optString("date") == day) strings(json.optJSONArray("ids")).toSet() else emptySet()
    }

    fun setMarks(context: Context, day: String, ids: List<String>): Boolean =
        save(context, MARKS, JSONObject().put("date", day).put("ids", JSONArray(ids)))

    /** Adds [id] to [day], or takes it out again. False when it was not kept. */
    fun toggle(context: Context, day: String, id: String): Boolean {
        val all = waiting(context).toMutableMap()
        val ids = all[day].orEmpty()
        all[day] = if (id in ids) ids - id else ids + id
        return saveWaiting(context, all)
    }

    /** Forgets taps the app has filed. One made since then stays. */
    fun filed(context: Context, day: String, ids: List<String>): Boolean {
        val all = waiting(context).toMutableMap()
        all[day] = all[day].orEmpty() - ids.toSet()
        return saveWaiting(context, all)
    }

    private fun saveWaiting(context: Context, all: Map<String, List<String>>): Boolean {
        val json = JSONObject()
        for ((day, ids) in all) if (ids.isNotEmpty()) json.put(day, JSONArray(ids))
        return save(context, WAITING, json)
    }

    private fun strings(array: JSONArray?): List<String> =
        if (array == null) emptyList() else (0 until array.length()).map { array.optString(it) }

    private fun load(context: Context, name: String): JSONObject? = try {
        val bytes = File(context.filesDir, name).takeIf { it.exists() }?.readBytes()
        if (bytes == null || bytes.size <= IV) {
            null
        } else {
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, bytes, 0, IV))
            JSONObject(String(cipher.doFinal(bytes, IV, bytes.size - IV), Charsets.UTF_8))
        }
    } catch (e: Exception) {
        null
    }

    private fun save(context: Context, name: String, json: JSONObject): Boolean = try {
        val file = File(context.filesDir, name)
        if (json.length() == 0) {
            !file.exists() || file.delete()
        } else {
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.ENCRYPT_MODE, key())
            // Renamed into place, so a half-written file is never read.
            val draft = File(context.filesDir, "$name.tmp")
            draft.writeBytes(cipher.iv + cipher.doFinal(json.toString().toByteArray(Charsets.UTF_8)))
            draft.renameTo(file)
        }
    } catch (e: Exception) {
        false
    }

    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(KEY, null) as? SecretKey)?.let { return it }
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").run {
            init(
                KeyGenParameterSpec.Builder(
                    KEY,
                    KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
                )
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .build(),
            )
            generateKey()
        }
    }
}

/**
 * A tap on the quick log widget. Not exported: only our own widget sends it.
 *
 * The widget offers this only while nothing is private. The rule is checked
 * again here, because a widget drawn a moment ago may be out of date.
 */
class QuickLogReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.data?.schemeSpecificPart
        val state = HomeWidgetStore.read(context)
        val locked = context.getSystemService(KeyguardManager::class.java)?.isDeviceLocked != false
        if (!locked && !state.private && state.quick.any { it.id == id }) {
            // Today is the day of the tap, not the day the widget was drawn.
            QuickLogStore.toggle(context, HomeWidgetStore.todayKey(), id!!)
        }
        HomeWidgetRenderer.refreshAll(context)
    }

    companion object {
        fun tap(context: Context, id: String): PendingIntent = PendingIntent.getBroadcast(
            context,
            id.hashCode(),
            Intent(context, QuickLogReceiver::class.java).setData(Uri.fromParts("quick", id, null)),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
