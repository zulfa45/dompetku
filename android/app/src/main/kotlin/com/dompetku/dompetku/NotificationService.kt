package com.dompetku.dompetku

import android.app.Notification
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import io.flutter.plugin.common.EventChannel
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID

class NotificationService : NotificationListenerService() {

    companion object {
        var eventSink: EventChannel.EventSink? = null
        private val mainHandler = Handler(Looper.getMainLooper())
        private const val PREFS_NAME = "dompetku_background_queue"
        private const val KEY_PENDING = "pending_notifications"

        @Synchronized
        fun getPendingNotifications(context: Context): List<Map<String, Any>> {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val jsonString = prefs.getString(KEY_PENDING, "[]") ?: "[]"
            val jsonArray = JSONArray(jsonString)
            val list = mutableListOf<Map<String, Any>>()
            for (i in 0 until jsonArray.length()) {
                val obj = jsonArray.getJSONObject(i)
                list.add(
                    mapOf(
                        "id" to obj.optString("id"),
                        "packageName" to obj.optString("packageName"),
                        "title" to obj.optString("title"),
                        "text" to obj.optString("text"),
                        "timestamp" to obj.optLong("timestamp")
                    )
                )
            }
            return list
        }

        @Synchronized
        fun clearPendingNotifications(context: Context, ids: List<String>? = null) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            if (ids == null || ids.isEmpty()) {
                prefs.edit().remove(KEY_PENDING).apply()
            } else {
                val jsonString = prefs.getString(KEY_PENDING, "[]") ?: "[]"
                val jsonArray = JSONArray(jsonString)
                val newArray = JSONArray()
                val idSet = ids.toSet()
                for (i in 0 until jsonArray.length()) {
                    val obj = jsonArray.getJSONObject(i)
                    val id = obj.optString("id")
                    if (!idSet.contains(id)) {
                        newArray.put(obj)
                    }
                }
                prefs.edit().putString(KEY_PENDING, newArray.toString()).apply()
            }
        }

        @Synchronized
        fun saveToBackgroundQueue(context: Context, id: String, packageName: String, title: String, text: String, timestamp: Long) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val jsonString = prefs.getString(KEY_PENDING, "[]") ?: "[]"
            val jsonArray = JSONArray(jsonString)
            val obj = JSONObject().apply {
                put("id", id)
                put("packageName", packageName)
                put("title", title)
                put("text", text)
                put("timestamp", timestamp)
            }
            jsonArray.put(obj)
            prefs.edit().putString(KEY_PENDING, jsonArray.toString()).apply()
        }
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        super.onNotificationPosted(sbn)
        if (sbn == null) return

        try {
            val packageName = sbn.packageName ?: return
            val extras = sbn.notification?.extras ?: return

            val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString() ?: ""
            val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString() ?: ""
            val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString() ?: ""
            val subText = extras.getCharSequence(Notification.EXTRA_SUB_TEXT)?.toString() ?: ""

            val combinedText = buildString {
                if (text.isNotEmpty()) append(text)
                if (bigText.isNotEmpty() && bigText != text) {
                    if (isNotEmpty()) append(" ")
                    append(bigText)
                }
                if (subText.isNotEmpty() && subText != text && subText != bigText) {
                    if (isNotEmpty()) append(" ")
                    append(subText)
                }
            }

            if (title.isEmpty() && combinedText.isEmpty()) return

            val id = UUID.randomUUID().toString()
            val timestamp = sbn.postTime

            // 1. Kunci dan simpan data notifikasi ke Persistent Storage Latar Belakang detik itu juga!
            saveToBackgroundQueue(applicationContext, id, packageName, title, combinedText, timestamp)

            // 2. Jika Flutter sedang aktif di layar, kirim juga realtime event
            val payload = mapOf(
                "id" to id,
                "packageName" to packageName,
                "title" to title,
                "text" to combinedText,
                "timestamp" to timestamp
            )

            mainHandler.post {
                eventSink?.success(payload)
            }
        } catch (e: Exception) {
            e.printStackTrace()
        }
    }

    override fun onNotificationRemoved(sbn: StatusBarNotification?) {
        super.onNotificationRemoved(sbn)
    }
}
