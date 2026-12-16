package com.link.bank

import android.content.Intent
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Bundle
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

internal class EntryPoints(private val activity: MainActivity) {
    private companion object {
        const val CHANNEL = "linkbank/entry_points"
        const val SHORTCUT_ACTION = "com.link.bank.action.OPEN_SAVED_LINK"
        const val SITE_ID = "com.link.bank.extra.SITE_ID"
        const val PENDING_STATE = "linkbank.pending_entries"
        const val MAX_PENDING = 16
        const val MAX_TEXT_LENGTH = 8192
        const val MAX_SITE_ID_LENGTH = 128
    }

    private data class Entry(val type: String, val value: String)

    private val pending = ArrayDeque<Entry>()
    private var channel: MethodChannel? = null

    fun attach(messenger: BinaryMessenger, isTv: Boolean) {
        channel = MethodChannel(messenger, CHANNEL).also { bridge ->
            bridge.setMethodCallHandler { call, result ->
                when (call.method) {
                    "drainEntries" -> {
                        val entries = pending.map { mapOf("type" to it.type, "value" to it.value) }
                        pending.clear()
                        result.success(entries)
                    }
                    "supportsPinnedShortcuts" -> result.success(!isTv && supportsPinning())
                    "pinShortcut" -> result.success(
                        !isTv && pin(call.argument<String>("id"), call.argument<String>("label")),
                    )
                    else -> result.notImplemented()
                }
            }
        }
    }

    fun detach() {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    fun restore(intent: Intent, state: Bundle?) {
        if (state == null) {
            receive(intent)
        } else {
            state.getStringArrayList(PENDING_STATE)?.chunked(2)?.forEach {
                if (it.size == 2) pending.addLast(Entry(it[0], it[1]))
            }
        }
    }

    fun save(state: Bundle) {
        state.putStringArrayList(PENDING_STATE, ArrayList(pending.flatMap { listOf(it.type, it.value) }))
    }

    fun receive(intent: Intent) {
        val entry = try {
            parseEntry(intent)
        } catch (_: RuntimeException) {
            // An exported activity can receive malformed extra data.
            Log.w("LinkBank", "Ignoring malformed share or shortcut intent")
            null
        } ?: return
        if (pending.size >= MAX_PENDING) pending.removeFirst()
        pending.addLast(entry)
        channel?.invokeMethod("entriesAvailable", null)
    }

    private fun parseEntry(intent: Intent): Entry? {
        return when (intent.action) {
            Intent.ACTION_SEND -> {
                if (intent.type != "text/plain") return null
                val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)
                    ?: intent.clipData?.takeIf { it.itemCount > 0 }?.getItemAt(0)?.text
                    ?: return null
                if (text.length > MAX_TEXT_LENGTH || text.isBlank()) return null
                Entry("share", text.toString())
            }
            SHORTCUT_ACTION -> {
                val siteId = intent.getStringExtra(SITE_ID) ?: return null
                if (siteId.length > MAX_SITE_ID_LENGTH || siteId.isBlank()) return null
                Entry("shortcut", siteId)
            }
            else -> null
        }
    }

    private fun supportsPinning(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        return activity.getSystemService(ShortcutManager::class.java)?.isRequestPinShortcutSupported == true
    }

    private fun pin(siteId: String?, label: String?): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O || !supportsPinning()) return false
        if (siteId.isNullOrBlank() || siteId.length > MAX_SITE_ID_LENGTH || label.isNullOrBlank()) {
            return false
        }
        val manager = activity.getSystemService(ShortcutManager::class.java) ?: return false
        val openSite = Intent(activity, MainActivity::class.java)
            .setAction(SHORTCUT_ACTION)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            .putExtra(SITE_ID, siteId)
        val name = label.trim()
        return try {
            val shortcut = ShortcutInfo.Builder(activity, "saved-link:$siteId")
                .setShortLabel(shortcutLabel(name, 10))
                .setLongLabel(shortcutLabel(name, 25))
                .setIcon(Icon.createWithResource(activity, R.mipmap.ic_launcher))
                .setIntent(openSite)
                .build()
            manager.requestPinShortcut(shortcut, null)
        } catch (error: RuntimeException) {
            Log.w("LinkBank", "The launcher could not request a pinned shortcut", error)
            false
        }
    }

    private fun shortcutLabel(label: String, maxCodePoints: Int): String {
        val count = minOf(label.codePointCount(0, label.length), maxCodePoints)
        return label.substring(0, label.offsetByCodePoints(0, count))
    }
}
