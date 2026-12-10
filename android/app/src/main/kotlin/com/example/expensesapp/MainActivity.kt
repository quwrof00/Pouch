package com.example.expensesapp

import android.content.ComponentName
import android.content.Intent
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val methodChannelName = "com.example.expensesapp/notification_access"
    private val eventChannelName = "com.example.expensesapp/transaction_events"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, methodChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isNotificationAccessGranted" -> {
                        result.success(isNotificationServiceEnabled())
                    }
                    "openNotificationAccessSettings" -> {
                        val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(null)
                    }
                    "getInitialNotificationReferenceId" -> {
                        val refId = intent?.getStringExtra("open_reference_id")
                        intent?.removeExtra("open_reference_id")
                        result.success(refId)
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, eventChannelName)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    NotificationEventBridge.setEventSink(events)
                }

                override fun onCancel(arguments: Any?) {
                    NotificationEventBridge.setEventSink(null)
                }
            })
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val refId = intent.getStringExtra("open_reference_id")
        if (refId != null) {
            intent.removeExtra("open_reference_id")
            NotificationEventBridge.emit(mapOf("openReferenceId" to refId))
        }
    }

    private fun isNotificationServiceEnabled(): Boolean {
        val flat = Settings.Secure.getString(
            contentResolver,
            "enabled_notification_listeners"
        ) ?: return false
        val componentName = ComponentName(this, GPayNotificationListenerService::class.java)
        return flat.split(":").any {
            ComponentName.unflattenFromString(it) == componentName
        }
    }
}
