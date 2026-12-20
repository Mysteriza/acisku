package com.acisku.acisku

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import androidx.core.app.NotificationManagerCompat
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.text.NumberFormat
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Read transaction notifications from banks and offer recording.
 *
 * Flow: incoming bank notification → nominal and transaction direction interpreted →
 * candidate saved to widget storage → Acisku notification appears. Beat
 * on notification it launches [MainActivity] with `acisku://data-bank`,
 * Then Dart opens the transaction form which has been filled in with the nominal amount, type, etc
 * wallet. Users just select a category and write a note.
 *
 * This service only touches supported bank packages; another notification
 * ignored without reading the contents. Processing only takes place when the user
 * turned on "Read bank notifications" in Settings, so turned that switch off
 * stops everything even though system permissions are still active. */
class BankNotificationService : NotificationListenerService() {

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        val pkgName = sbn?.packageName ?: return
        val bank = Bank.fromPackage(pkgName) ?: return
        if (!BankPreferences.isActive(this)) {
            BankPreferences.log(this, "${bank.label}: diabaikan, sakelar mati")
            return
        }

        val extras = sbn.notification?.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString().orEmpty()
        // Group summary notifications ("3 notifications") do not contain text
        // transactions; bigText is used first because long text is truncated.
        val text = (
            extras.getCharSequence(Notification.EXTRA_BIG_TEXT)
                ?: extras.getCharSequence(Notification.EXTRA_TEXT)
            )?.toString().orEmpty()
        if (text.isBlank()) return

        val result = BankParser.parse(title, text)
        if (result == null) {
            BankPreferences.log(this, "${bank.label}: teks tidak dikenali")
            return
        }
        BankPreferences.log(
            this,
            "${bank.label}: transaksi terdeteksi (${result.type})",
        )
        val entry = BankPreferences.saveCandidate(this, bank, result)
        showRequest(bank, result, entry)
    }

    /**
     * Acisku notifications that offer recording.
     *
     * Each candidate uses their own notification ID and URI data, so there are two
     * consecutive transactions do not overwrite each other: old notifications can still be used
     * is tapped and opens its own transaction. */
    private fun showRequest(
        bank: Bank,
        result: BankParser.BankParseResult,
        entry: BankPreferences.NewCandidate,
    ) {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL_ID,
                getString(R.string.bank_channel),
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                description = getString(R.string.bank_channel_description)
                setShowBadge(true)
            },
        )

        // `this` inside apply{} is an Intent, so the context is saved first.
        val ctx = this
        val launch = Intent(this, MainActivity::class.java).apply {
            data = WidgetAction.uri(ctx, "record-bank")
                .buildUpon()
                .appendQueryParameter("id", entry.id)
                .build()
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        val openForm = PendingIntent.getActivity(
            this,
            entry.notifId,
            launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val notification = Notification.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("${formatRupiah(result.amount)} · ${bank.label}")
            .setContentText(getString(R.string.bank_request))
            .setContentIntent(openForm)
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
            // The amount is not displayed on the lock screen: this notification is loading
            // financial data and can be read by other people holding the device.
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .build()

        manager.notify(entry.notifId, notification)
    }

    private fun formatRupiah(value: Long): String =
        "Rp" + NumberFormat.getNumberInstance(Locale("in", "ID")).format(value)

    /**
     * Supported banks. The package is checked, not the sender's name.
     *
     * The package name is written **exactly** and compared with `==`, not
     * `contains`: Android package names are case sensitive (note the case
     *B in `digitalBanking`), and matching some will open the door
     * for other applications that name themselves similarly. If it's one of the banks
     * changed the package name, reading for that bank stopped without a message —
     *update here, then make sure the original package name passes
     * `adb shell dumpsys notification` when the bank notification appears. */
    enum class Bank(val pkgName: String, val label: String) {
        JAGO("com.jago.digitalBanking", "Jago"),
        BRI("id.co.bri.brimo", "BRI"),
        ;

        companion object {
            fun fromPackage(pkgName: String): Bank? =
                entries.firstOrNull { it.pkgName == pkgName }
        }
    }
}

/**
 * Bank notification text interpreter.
 *
 * Jago Example: "You have paid IDR 39,000 to TIANLALA PAHLAWAN. Need
 * help? Please Ask Jago on 1500 746."
 *
 * This interpreter only determines the nominal, direction and counterparty of the transaction. Mapping to
 * wallet and form preparation is done by Dart, because that's where the list is
 * user wallet located. */
internal object BankParser {

    data class BankParseResult(
        val amount: Long,
        val type: String,
        val counterparty: String?,
        val doubtful: Boolean,
    )

    const val OUTFLOW = "expense"
    const val INFLOW = "income"

    /** `Rp. 39,000`, `Rp. 39,000`, `Rp. 50,000.00`. */
    private val AMOUNT_PATTERN = Regex("""Rp\.?\s?(\d[\d.,]*)""", RegexOption.IGNORE_CASE)

    /** The prefix that indicates the number after it is the balance, not the nominal. */
    private val BALANCE_MARKERS = listOf("saldo")

    /** The prefix that makes up the "opponent name" is not actually the name of the person or shop. */
    private val NON_COUNTERPARTY_PREFIXES = listOf("rekening", "akun", "nomor")

    /** Long strings of numbers indicate account numbers, not names. */
    private val LONG_DIGITS = Regex("""\d{6,}""")

    private val OUTFLOW_WORDS = listOf(
        "membayar", "pembayaran", "debit", "keluar", "penarikan", "tarik tunai",
        "mengirim", "transfer ke", "belanja", "bayar",
    )
    private val INFLOW_WORDS = listOf("menerima", "diterima", "kredit", "masuk")

    /**
     * A word that refers to the action of adding to a balance, not the direction of money.
     *
     * "Top up" appears in two opposite directions: top up e-wallet balance
     * use money from this account (out), while topping up this account
     * from another bank means money is coming in. The direction is read from the preposition. */
    private val TOP_UP_WORDS =
        listOf("top up", "topup", "isi saldo", "tambah saldo")

    fun parse(title: String, text: String): BankParseResult? {
        val combined = "$title $text".trim()
        val amount = amountFrom(combined) ?: return null
        if (amount <= 0L) return null

        val direction = directionFrom(combined.lowercase(Locale.ROOT))
        val type = if (direction == true) INFLOW else OUTFLOW

        return BankParseResult(
            amount = amount,
            type = type,
            counterparty = counterpartyFrom(text, type),
            // Without a definite direction, transactions are still offered as
            // expenditure but marked doubtful for users to check.
            doubtful = direction == null,
        )
    }

    /** `true` if money comes in, `false` if it goes out, `null` if uncertain. */
    private fun directionFrom(lowerText: String): Boolean? {
        val outflowIndex = earliestWord(lowerText, OUTFLOW_WORDS)
        val inflowIndex = earliestWord(lowerText, INFLOW_WORDS)

        // The word that states the direction directly always wins, and more
        // The initial one takes precedence because one notification can contain both.
        if (inflowIndex != null && (outflowIndex == null || inflowIndex < outflowIndex)) return true
        if (outflowIndex != null) return false

        if (TOP_UP_WORDS.none { lowerText.contains(it) }) return null

        val hasTo = lowerText.contains(" ke ")
        val hasFrom = lowerText.contains(" dari ")
        if (hasTo == hasFrom) return null
        return hasFrom
    }

    /** The position of the earliest occurrence of the word list, or `null`. */
    private fun earliestWord(text: String, words: List<String>): Int? =
        words.mapNotNull { word ->
            val position = text.indexOf(word)
            if (position < 0) null else position
        }.minOrNull()

    /**
     * Rupiah does not use decimals, so the part before the comma is taken and the period
     * thousands thrown away. "39,000" → 39000, "50,000.00" → 50000.
     *
     * Numbers preceded by the word "balance" are skipped because they are not nominal
     * transaction; BRI notifications can contain both. */
    private fun amountFrom(text: String): Long? {
        for (match in AMOUNT_PATTERN.findAll(text)) {
            val start = match.range.first
            val before = text.substring((start - 24).coerceAtLeast(0), start)
                .lowercase(Locale.ROOT)
            if (BALANCE_MARKERS.any { before.contains(it) }) continue

            val digits = match.groupValues[1].substringBefore(',').replace(".", "")
            return digits.toLongOrNull()
        }
        return null
    }

    /**
     * Name of transaction partner, used as initial note on the form.
     *
     * Taken from "to ..." or "from ..." to the first punctuation mark, because
     * after that is usually a bank help sentence. A name that turns out to be a number
     * account emptied. */
    private fun counterpartyFrom(text: String, type: String): String? {
        val markers = if (type == INFLOW) {
            listOf(" dari ", " ke ")
        } else {
            listOf(" ke ", " kepada ")
        }

        for (p in markers) {
            val tail = text.substringAfter(p, "")
            if (tail.isBlank()) continue

            val name = tail.substringBefore('.').substringBefore(',').trim()
            if (name.isEmpty()) continue
            if (NON_COUNTERPARTY_PREFIXES.any { name.lowercase(Locale.ROOT).startsWith(it) }) continue
            if (LONG_DIGITS.containsMatchIn(name)) continue
            return name.take(80)
        }
        return null
    }
}

/** Bookmarks used with this service and the Dart side. */
internal object BankPreferences {
    const val ACTIVE_KEY = "w_read_bank"
    const val CANDIDATE_KEY = "w_candidate_bank"
    const val SEQUENCE_KEY = "w_sequence_bank"
    const val DEBUG_KEY = "w_debug"
    const val LOG_KEY = "w_log_bank"
    private const val MAX_LOG_LINES = 20
    private const val MAX_CANDIDATES = 10
    private const val INITIAL_NOTIF_ID = 8000

    /** Newly saved candidates, complete with notification ID. */
    data class NewCandidate(val id: String, val notifId: Int)

    fun isActive(context: Context): Boolean =
        HomeWidgetPlugin.getData(context).getString(ACTIVE_KEY, "0") == "1"

    /**
     * Activity log for `debug.log`, written when the application is not running.
     *
     * This service lives without the Flutter engine, so the line is entrusted to
     * Widget storage then Dart reads when app is opened. Just the name of the bank
     * and the results of the recorded interpretation — the nominal and contents of the message were never received. */
    fun log(context: Context, message: String) {
        val data = HomeWidgetPlugin.getData(context)
        if (data.getString(DEBUG_KEY, "0") != "1") return
        val clock = SimpleDateFormat("HH:mm:ss", Locale.ROOT).format(Date())
        val oldValue = data.getString(LOG_KEY, "").orEmpty()
        val lines = (
            oldValue.split('\n').filter { it.isNotBlank() } + "$clock $message"
            ).takeLast(MAX_LOG_LINES)
        data.edit().putString(LOG_KEY, lines.joinToString("\n")).apply()
    }

    /**
     * Save transaction candidates for Dart to read.
     *
     * Only the interpretation results are saved — **not** the original notification text.
     * This storage is a regular file (not encrypted), while text
     * bank notification contains the name of the transaction partner and the complete sentence; which
     * the form required is only the nominal, direction and name of the opponent. */
    fun saveCandidate(
        context: Context,
        bank: BankNotificationService.Bank,
        result: BankParser.BankParseResult,
    ): NewCandidate {
        val data = HomeWidgetPlugin.getData(context)
        val list = readList(data)
        val sequence = data.getInt(SEQUENCE_KEY, 0) + 1
        val id = "${System.currentTimeMillis()}-$sequence"
        val notifId = INITIAL_NOTIF_ID + (sequence % 1000)

        list.put(
            JSONObject().apply {
                put("id", id)
                put("notif", notifId)
                put("app", bank.label)
                put("amount", result.amount)
                put("type", result.type)
                put("doubtful", result.doubtful)
                put("counterparty", result.counterparty.orEmpty())
                put("time", System.currentTimeMillis())
            },
        )

        // Queues are limited so storage doesn't grow endlessly;
        // the oldest notification was also canceled so as not to appoint a candidate
        // it's been thrown away.
        while (list.length() > MAX_CANDIDATES) {
            val oldValue = list.getJSONObject(0)
            val oldNotifId = oldValue.optInt("notif", 0)
            if (oldNotifId > 0) {
                NotificationManagerCompat.from(context).cancel(oldNotifId)
            }
            list.remove(0)
        }

        data.edit()
            .putString(CANDIDATE_KEY, list.toString())
            .putInt(SEQUENCE_KEY, sequence)
            .apply()
        return NewCandidate(id = id, notifId = notifId)
    }

    /** Saved queue of candidates; the old format (one object) is adopted. */
    private fun readList(data: SharedPreferences): JSONArray {
        val rawValue = data.getString(CANDIDATE_KEY, null) ?: return JSONArray()
        return try {
            val clean = rawValue.trim()
            if (clean.startsWith("[")) {
                JSONArray(clean)
            } else {
                JSONArray().put(JSONObject(clean))
            }
        } catch (_: JSONException) {
            JSONArray()
        }
    }
}

/** Name of Acisku notification channel for listing offers. */
private const val CHANNEL_ID = "acisku_bank"
