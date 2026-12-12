package com.example.expensesapp

import android.app.Activity
import android.app.NotificationManager
import android.content.Context
import android.os.Bundle
import android.text.InputType
import android.view.View
import android.widget.ArrayAdapter
import android.widget.Button
import android.widget.CheckBox
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.Spinner
import android.widget.TextView

class QuickCategorizeActivity : Activity() {

    private var saved = false
    private var refId: String? = null
    private var amountPaise: Int = 0
    private var merchant: String = "Transaction"
    private var direction: String = "debit"
    private var sourceApp: String = "Bank SMS"

    private val categories = listOf(
        "food" to "Food",
        "transport" to "Transport",
        "shopping" to "Shopping",
        "entertainment" to "Entertainment",
        "bills" to "Bills",
        "education" to "Education",
        "health" to "Health",
        "subscriptions" to "Subscriptions",
        "other" to "Other",
    )

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        refId = intent.getStringExtra("open_reference_id")
        amountPaise = intent.getIntExtra("amountPaise", 0)
        merchant = intent.getStringExtra("merchant") ?: "Transaction"
        direction = intent.getStringExtra("direction") ?: "debit"
        sourceApp = intent.getStringExtra("sourceApp") ?: "Bank SMS"
        val notificationId = intent.getIntExtra("notificationId", -1)

        val pad = (20 * resources.displayMetrics.density).toInt()
        val layout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(pad, pad, pad, pad)
        }

        val rupees = String.format("%.2f", amountPaise / 100.0)
        val titleView = TextView(this).apply {
            text = "Categorize ₹$rupees • $merchant"
            textSize = 18f
            setPadding(0, 0, 0, pad / 2)
        }
        layout.addView(titleView)

        val spinner = Spinner(this).apply {
            adapter = ArrayAdapter(
                this@QuickCategorizeActivity,
                android.R.layout.simple_spinner_dropdown_item,
                categories.map { it.second }
            )
        }
        layout.addView(spinner)

        val merchantInput = EditText(this).apply {
            hint = "Merchant / Person"
            setText(merchant)
        }
        layout.addView(merchantInput)

        val shareInput = EditText(this).apply {
            hint = "Your share (₹)"
            inputType = InputType.TYPE_CLASS_NUMBER or InputType.TYPE_NUMBER_FLAG_DECIMAL
            visibility = View.GONE
        }
        val sharedCheck = CheckBox(this).apply {
            text = "Shared expense"
            setOnCheckedChangeListener { _, isChecked ->
                shareInput.visibility = if (isChecked) View.VISIBLE else View.GONE
            }
        }
        layout.addView(sharedCheck)
        layout.addView(shareInput)

        val saveBtn = Button(this).apply {
            text = "Save"
            setOnClickListener {
                saved = true
                val selectedCategoryId = categories[spinner.selectedItemPosition].first
                val editedMerchant = merchantInput.text.toString().trim().ifEmpty { merchant }
                val isShared = sharedCheck.isChecked
                var personalPaise = amountPaise
                var pendingReimb = 0
                if (isShared) {
                    val parsed = shareInput.text.toString().trim().toDoubleOrNull()
                    if (parsed != null && parsed > 0) {
                        val candidate = Math.round(parsed * 100).toInt()
                        if (candidate <= amountPaise) {
                            personalPaise = candidate
                            pendingReimb = amountPaise - candidate
                        }
                    }
                }
                if (refId != null && amountPaise > 0) {
                    NotificationEventBridge.emit(
                        mapOf(
                            "amountPaise" to personalPaise,
                            "totalAmountPaise" to amountPaise,
                            "personalSharePaise" to personalPaise,
                            "pendingReimbursementPaise" to pendingReimb,
                            "isShared" to isShared,
                            "currency" to "INR",
                            "merchant" to editedMerchant,
                            "direction" to direction,
                            "timestampMillis" to System.currentTimeMillis(),
                            "sourceApp" to sourceApp,
                            "referenceId" to refId,
                            "categoryId" to selectedCategoryId,
                        )
                    )
                }
                if (notificationId != -1) {
                    val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                    manager.cancel(notificationId)
                }
                finish()
            }
        }
        layout.addView(saveBtn)

        setContentView(layout)
    }

    override fun onDestroy() {
        if (!saved && refId != null && amountPaise > 0) {
            NotificationEventBridge.emit(
                mapOf(
                    "amountPaise" to amountPaise,
                    "currency" to "INR",
                    "merchant" to merchant,
                    "direction" to direction,
                    "timestampMillis" to System.currentTimeMillis(),
                    "sourceApp" to sourceApp,
                    "referenceId" to refId,
                )
            )
        }
        super.onDestroy()
    }
}
