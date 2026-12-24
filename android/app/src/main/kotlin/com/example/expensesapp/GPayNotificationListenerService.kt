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
        private val SMS_PACKAGES = setOf(
            "com.google.android.apps.messaging",
            "com.android.mms",
            "com.oneplus.mms",
            "com.oplus.mms",
            "com.samsung.android.messaging"
        )
        private val VERIFIED_BANK_SENDERS = setOf(
            "HDFCBK", "SBIUPI", "SBIPSG", "SBICRD", "ICICIB", "AXISBK",
            "KOTAKB", "YESBNK", "INDUSB", "IDFCFB", "FEDBNK", "PNBSMS",
            "BOIIND", "CANBNK", "UNIONB", "PAYTMB", "AIRBNK"
        )
        private val REF_NUMBER_REGEX = Regex("""\b(?:Ref|UTR|UPI\s*Ref)[:\s#]*([A-Za-z0-9]{8,22})""", RegexOption.IGNORE_CASE)
        private val AMOUNT_REGEX = Regex("""(?:₹|Rs\.?\s*|INR\s*)([0-9,]+(?:\.[0-9]{1,2})?)""", RegexOption.IGNORE_CASE)
        private val LINE_TO_REGEX = Regex("""(?m)^\s*To\s+([A-Za-z0-9\s&._-]{2,40}?)\s*$""", RegexOption.IGNORE_CASE)
        private val PAID_TO_REGEX = Regex("""(?:Paid|Sent|debited.*?to|at)\s+(?:₹|Rs\.?\s*|INR\s*)?[0-9,]*\.?[0-9]*\s*(?:to|at|towards)?\s*([A-Za-z0-9\s&._-]{2,40}?)(?:\s+on|\s+via|\s+Ref|\.|$)""", RegexOption.IGNORE_CASE)
        private val PAID_YOU_REGEX = Regex("""^(.+?)\s+paid\s+you\s+(?:₹|Rs\.?\s*)""", RegexOption.IGNORE_CASE)
        private val RECEIVED_FROM_REGEX = Regex("""(?:Received|Got)\s+(?:₹|Rs\.?\s*)[0-9,]+(?:\.[0-9]{1,2})?\s+from\s+(.+?)(?:\s+on|\s+via|\.|$)""", RegexOption.IGNORE_CASE)
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return
        val pkg = sbn.packageName
        val isGpay = pkg == GPAY_PACKAGE
        val isSms = pkg in SMS_PACKAGES
        if (!isGpay && !isSms) return

        val extras = sbn.notification.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim() ?: ""
        val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim() ?: ""
        val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()?.trim() ?: ""
        val subText = extras.getCharSequence(Notification.EXTRA_SUB_TEXT)?.toString()?.trim() ?: ""
        val combined = listOf(title, text, bigText, subText).filter { it.isNotEmpty() }.joinToString(" ")
        android.util.Log.d("GPayListener", "Notif ($pkg): title='$title' text='$text' bigText='$bigText'")
        if (combined.isEmpty()) return

        if (isSms) {
            val senderUpper = title.uppercase()
            val isVerifiedBank = VERIFIED_BANK_SENDERS.any { senderUpper.contains(it) }
            if (!isVerifiedBank) return

            val lower = combined.lowercase()
            // Reject OTPs, promos, loans, failed/declined, and payment requests
            val blockedTerms = listOf(
                "otp", "verification", "one time password",
                "pre-approved", "loan", "offer", "cashback",
                "voucher", "apply now", "reward", "win ",
                "failed", "declined", "unsuccessful",
                "requested", "collect request", "has requested",
                "statement", "minimum due", "bill due"
            )
            if (blockedTerms.any { lower.contains(it) }) return

            val hasStrictAction = Regex(
                """\b(?:debited|credited|spent)\b|(?:sent|paid)\s+(?:₹|rs\.?\s*|inr\s*)[0-9]""",
                RegexOption.IGNORE_CASE
            ).containsMatchIn(combined)
            val hasBankContext = combined.contains("A/C", ignoreCase = true) ||
                combined.contains("Acct", ignoreCase = true) ||
                combined.contains("Card", ignoreCase = true) ||
                combined.contains("Ref ", ignoreCase = true) ||
                combined.contains("UTR", ignoreCase = true) ||
                combined.contains("UPI", ignoreCase = true)
            if (!hasStrictAction || !hasBankContext) return
        }

        val amountMatch = AMOUNT_REGEX.find(combined) ?: return
        val amountStr = amountMatch.groupValues[1].replace(",", "")
        val amountDouble = amountStr.toDoubleOrNull() ?: return
        val amountPaise = Math.round(amountDouble * 100).toInt()
        if (amountPaise <= 0) return

        val isCredit = combined.contains("paid you", ignoreCase = true) ||
            combined.contains("received", ignoreCase = true) ||
            combined.contains("credited", ignoreCase = true) ||
            combined.contains("got ", ignoreCase = true)

        val merchant = extractMerchant(title, text, isCredit)

        val bankRef = REF_NUMBER_REGEX.find(combined)?.groupValues?.getOrNull(1)
        val referenceId = if (bankRef != null) "bank_ref_$bankRef" else "${sbn.key}_${sbn.postTime}"

        val payload = mapOf<String, Any?>(
            "amountPaise" to amountPaise,
            "currency" to "INR",
            "merchant" to merchant,
            "direction" to if (isCredit) "credit" else "debit",
            "timestampMillis" to sbn.postTime,
            "sourceApp" to if (isGpay) "Google Pay" else "Bank SMS",
            "referenceId" to referenceId
        )

        NotificationEventBridge.emit(payload)
        showCategorizationPrompt(
            merchant = merchant,
            amountPaise = amountPaise,
            notificationId = sbn.postTime.toInt(),
            referenceId = referenceId,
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

        val launchIntent = Intent(this, QuickCategorizeActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("open_reference_id", referenceId)
            putExtra("amountPaise", amountPaise)
            putExtra("merchant", merchant)
            putExtra("notificationId", notificationId)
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
        if (isCredit) {
            PAID_YOU_REGEX.find(title)?.let { return it.groupValues[1].trim() }
            RECEIVED_FROM_REGEX.find(combined)?.let { return it.groupValues[1].trim() }
        } else {
            LINE_TO_REGEX.find(text)?.let { return it.groupValues[1].trim() }
            PAID_TO_REGEX.find(combined)?.let { return it.groupValues[1].trim() }
        }
        return if (title.isNotEmpty() && !title.contains("Google Pay", ignoreCase = true)) {
            title
        } else {
            "Google Pay"
        }
    }
}
