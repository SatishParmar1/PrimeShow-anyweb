package com.link.bank

import android.content.Context
import com.google.firebase.FirebaseApp
import com.google.firebase.analytics.FirebaseAnalytics
import com.google.firebase.crashlytics.FirebaseCrashlytics
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

internal object Telemetry {
    fun attach(context: Context, messenger: BinaryMessenger) {
        MethodChannel(messenger, "linkbank/telemetry").setMethodCallHandler { call, result ->
            val ready = FirebaseApp.getApps(context).any { it.name == FirebaseApp.DEFAULT_APP_NAME }
            if (call.method == "available") {
                result.success(ready)
                return@setMethodCallHandler
            }
            if (!ready) {
                result.error("unavailable", "Firebase is not configured", null)
                return@setMethodCallHandler
            }
            try {
                when (call.method) {
                    "analyticsEnabled" -> {
                        val enabled = call.arguments as? Boolean ?: false
                        val analytics = FirebaseAnalytics.getInstance(context)
                        analytics.setAnalyticsCollectionEnabled(enabled)
                        if (!enabled) analytics.resetAnalyticsData()
                    }
                    "crashEnabled" -> {
                        val enabled = call.arguments as? Boolean ?: false
                        val crash = FirebaseCrashlytics.getInstance()
                        // Kept by the SDK across launches, so a crash before
                        // Flutter starts is still reported next time.
                        crash.setCrashlyticsCollectionEnabled(enabled)
                        if (!enabled) crash.deleteUnsentReports()
                    }
                    "event" -> FirebaseAnalytics.getInstance(context)
                        .logEvent(call.arguments as String, null)
                    "dartError" -> {
                        val error = RuntimeException("Flutter ${call.argument<String>("type") ?: "Error"}")
                        val frames = call.argument<List<Map<String, Any>>>("frames").orEmpty()
                        error.stackTrace = frames.map {
                            StackTraceElement(
                                "dart",
                                it["symbol"] as String,
                                it["file"] as String,
                                it["line"] as Int,
                            )
                        }.toTypedArray()
                        FirebaseCrashlytics.getInstance().recordException(error)
                    }
                    else -> {
                        result.notImplemented()
                        return@setMethodCallHandler
                    }
                }
                result.success(null)
            } catch (error: Exception) {
                result.error("telemetry", error.javaClass.simpleName, null)
            }
        }
    }
}
