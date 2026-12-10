package com.example.expensesapp

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.os.Handler
import android.os.Looper
import androidx.core.app.NotificationCompat
import io.flutter.plugin.common.EventChannel

object NotificationEventBridge {
    private var eventSink: EventChannel.EventSink? = null
    private val pendingEvents = mutableListOf<Map<String, Any?>>()
    private val mainHandler = Handler(Looper.getMainLooper())

    fun setEventSink(sink: EventChannel.EventSink?) {
        eventSink = sink
        if (sink != null && pendingEvents.isNotEmpty()) {
            val copy = pendingEvents.toList()
            pendingEvents.clear()
            mainHandler.post {
                copy.forEach { sink.success(it) }
            }
        }
    }

    fun emit(payload: Map<String, Any?>) {
        val sink = eventSink
        if (sink != null) {
            mainHandler.post { sink.success(payload) }
        } else {
            pendingEvents.add(payload)
        }
    }
}

class GPayNotificationListenerService : NotificationListenerService() {

    companion object {
        private const val GPAY_PACKAGE = "com.google.android.apps.nbu.paisa.user"
        private val AMOUNT_REGEX = Regex("""(?:₹|Rs\.?\s*)([0-9,]+(?:\.[0-9]{1,2})?)""")
        private val PAID_TO_REGEX = Regex("""(?:Paid|Sent)\s+(?:₹|Rs\.?\s*)[0-9,]+(?:\.[0-9]{1,2})?\s+(?:to|at)\s+(.+?)(?:\s+on|\s+via|\.|$)""", RegexOption.IGNORE_CASE)
        private val RECEIVED_FROM_REGEX = Regex("""(?:Received|Got)\s+(?:₹|Rs\.?\s*)[0-9,]+(?:\.[0-9]{1,2})?\s+from\s+(.+?)(?:\s+on|\s+via|\.|$)""", RegexOption.IGNORE_CASE)
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null || sbn.packageName != GPAY_PACKAGE) return

        val extras = sbn.notification.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim() ?: ""
        val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim() ?: ""
        val combined = "$title $text".trim()
        if (combined.isEmpty()) return

        val amountMatch = AMOUNT_REGEX.find(combined) ?: return
        val amountStr = amountMatch.groupValues[1].replace(",", "")
        val amountDouble = amountStr.toDoubleOrNull() ?: return
        val amountPaise = Math.round(amountDouble * 100).toInt()
        if (amountPaise <= 0) return

        val isCredit = combined.contains("received", ignoreCase = true) ||
            combined.contains("credited", ignoreCase = true) ||
            combined.contains("got ", ignoreCase = true)

        val merchant = extractMerchant(title, text, isCredit)

        val payload = mapOf<String, Any?>(
            "amountPaise" to amountPaise,
            "currency" to "INR",
            "merchant" to merchant,
            "direction" to if (isCredit) "credit" else "debit",
            "timestampMillis" to sbn.postTime,
            "sourceApp" to "Google Pay",
            "referenceId" to "${sbn.key}_${sbn.postTime}"
        )

        NotificationEventBridge.emit(payload)
        showCategorizationPrompt(
            merchant = merchant,
            amountPaise = amountPaise,
            notificationId = sbn.postTime.toInt(),
            referenceId = "${sbn.key}_${sbn.postTime}",
        )
    }

    private fun showCategorizationPrompt(
        merchant: String,
        amountPaise: Int,
        notificationId: Int,
        referenceId: String,
    ) {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channelId = "expense_categorization"

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                channelId,
                "Expense Categorization",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Prompts to categorize detected UPI transactions"
            }
            manager.createNotificationChannel(channel)
        }

        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra("open_reference_id", referenceId)
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            notificationId,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val rupees = String.format("%.2f", amountPaise / 100.0)
        val notification = NotificationCompat.Builder(this, channelId)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Categorize ₹$rupees • $merchant")
            .setContentText("Tap to assign a category to this transaction.")
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()

        manager.notify(notificationId, notification)
    }

    private fun extractMerchant(title: String, text: String, isCredit: Boolean): String {
        val combined = "$title $text"
        val regex = if (isCredit) RECEIVED_FROM_REGEX else PAID_TO_REGEX
        val match = regex.find(combined)
        if (match != null) {
            return match.groupValues[1].trim()
        }
        return if (title.isNotEmpty() && !title.contains("Google Pay", ignoreCase = true)) {
            title
        } else {
            "Google Pay"
        }
    }
}
