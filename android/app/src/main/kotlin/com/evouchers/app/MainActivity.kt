package com.evouchers.app

import android.content.ContentResolver
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Exposes the SMS inbox to Dart.
 *
 * The selection is deliberately loose: messages are matched by the sender code
 * (913) OR by any of several body fragments (the payer MSISDN, the sale text,
 * the reversal text). Filtering only on the sender missed messages that
 * arrived from a different shortcode but describe the same payer, which is how
 * a phone total drifts from the real one.
 *
 * There is NO result limit: the whole inbox is returned, so vouchers from older
 * months are included in the reports. Parsing happens in Dart, where it can be
 * unit-tested without a device.
 */
class MainActivity : FlutterActivity() {

    private val channelName = "icc_record_scanner/sms"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "readVouchers" -> {
                        val senders = call.argument<List<String>>("senders") ?: listOf("913")
                        // New clients send a list; older callers sent one string.
                        val needles = call.argument<List<String>>("bodyContains")
                            ?: listOfNotNull(call.argument<String>("bodyContains"))
                        try {
                            result.success(readAllMessages(senders, needles))
                        } catch (e: SecurityException) {
                            result.error("PERMISSION_DENIED", "READ_SMS not granted", null)
                        } catch (e: Exception) {
                            result.error("SMS_FAILED", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * Every matching row of content://sms/inbox, newest first.
     *
     * The cursor is walked to the end on purpose. An earlier version stopped
     * after 2,000 rows, which silently hid older vouchers from the totals.
     */
    private fun readAllMessages(
        senders: List<String>,
        needles: List<String>
    ): List<Map<String, Any?>> {
        val out = ArrayList<Map<String, Any?>>()
        val resolver: ContentResolver = contentResolver

        val clauses = ArrayList<String>()
        val args = ArrayList<String>()

        if (senders.isNotEmpty()) {
            clauses.add("address IN (" + senders.joinToString(",") { "?" } + ")")
            args.addAll(senders)
        }
        for (needle in needles.map { it.trim() }.filter { it.isNotEmpty() }.distinct()) {
            clauses.add("body LIKE ?")
            args.add("%$needle%")
        }
        val selection = if (clauses.isEmpty()) null else clauses.joinToString(" OR ")

        resolver.query(
            Uri.parse("content://sms/inbox"),
            arrayOf("_id", "address", "body", "date"),
            selection,
            if (args.isEmpty()) null else args.toTypedArray(),
            "date DESC"
        )?.use { cursor ->
            val idIdx = cursor.getColumnIndexOrThrow("_id")
            val addrIdx = cursor.getColumnIndexOrThrow("address")
            val bodyIdx = cursor.getColumnIndexOrThrow("body")
            val dateIdx = cursor.getColumnIndexOrThrow("date")
            while (cursor.moveToNext()) {
                out.add(
                    mapOf(
                        "id" to cursor.getLong(idIdx).toString(),
                        "sender" to (cursor.getString(addrIdx) ?: ""),
                        "body" to (cursor.getString(bodyIdx) ?: ""),
                        "date" to cursor.getLong(dateIdx)
                    )
                )
            }
        }
        return out
    }
}
