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
 * Membaca notifikasi transaksi dari bank dan menawarkan pencatatan.
 *
 * Alur: notifikasi bank masuk → nominal dan arah transaksi ditafsirkan →
 * kandidat disimpan ke penyimpanan widget → notifikasi Acisku muncul. Ketukan
 * pada notifikasi itu meluncurkan [MainActivity] dengan `acisku://catat-bank`,
 * lalu Dart membuka formulir transaksi yang sudah terisi nominal, jenis, dan
 * dompet. Pengguna hanya memilih kategori dan menulis catatan.
 *
 * Layanan ini hanya menyentuh paket bank yang didukung; notifikasi lain
 * diabaikan tanpa dibaca isinya. Pemrosesan hanya berjalan bila pengguna
 * menyalakan "Baca notifikasi bank" di Pengaturan, jadi mematikan sakelar itu
 * menghentikan semuanya walau izin sistem masih aktif.
 */
class NotifikasiBankService : NotificationListenerService() {

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        val paket = sbn?.packageName ?: return
        val bank = Bank.dariPaket(paket) ?: return
        if (!PreferensiBank.aktif(this)) {
            PreferensiBank.catatLog(this, "${bank.label}: diabaikan, sakelar mati")
            return
        }

        val ekstra = sbn.notification?.extras ?: return
        val judul = ekstra.getCharSequence(Notification.EXTRA_TITLE)?.toString().orEmpty()
        // Notifikasi ringkasan grup ("3 notifications") tidak memuat teks
        // transaksi; bigText dipakai lebih dulu karena teks panjang dipotong.
        val teks = (
            ekstra.getCharSequence(Notification.EXTRA_BIG_TEXT)
                ?: ekstra.getCharSequence(Notification.EXTRA_TEXT)
            )?.toString().orEmpty()
        if (teks.isBlank()) return

        val hasil = PenafsirBank.tafsir(judul, teks)
        if (hasil == null) {
            PreferensiBank.catatLog(this, "${bank.label}: teks tidak dikenali")
            return
        }
        PreferensiBank.catatLog(
            this,
            "${bank.label}: transaksi terdeteksi (${hasil.tipe})",
        )
        val entri = PreferensiBank.simpanKandidat(this, bank, hasil)
        tampilkanPermintaan(bank, hasil, entri)
    }

    /**
     * Notifikasi Acisku yang menawarkan pencatatan.
     *
     * Tiap kandidat memakai id notifikasi dan data URI sendiri, sehingga dua
     * transaksi beruntun tidak saling menimpa: notifikasi lama tetap bisa
     * diketuk dan membuka transaksinya sendiri.
     */
    private fun tampilkanPermintaan(
        bank: Bank,
        hasil: PenafsirBank.Hasil,
        entri: PreferensiBank.KandidatBaru,
    ) {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.createNotificationChannel(
            NotificationChannel(
                KANAL,
                getString(R.string.bank_kanal),
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                description = getString(R.string.bank_kanal_ket)
                setShowBadge(true)
            },
        )

        // `this` di dalam apply{} adalah Intent, jadi konteksnya disimpan dulu.
        val konteks = this
        val buka = Intent(this, MainActivity::class.java).apply {
            data = AksiWidget.uri(konteks, "catat-bank")
                .buildUpon()
                .appendQueryParameter("k", entri.id)
                .build()
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        val bukaForm = PendingIntent.getActivity(
            this,
            entri.notifId,
            buka,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val notifikasi = Notification.Builder(this, KANAL)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("${rupiah(hasil.nominal)} · ${bank.label}")
            .setContentText(getString(R.string.bank_permintaan))
            .setContentIntent(bukaForm)
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
            // Nominal tidak ditampilkan di layar kunci: notifikasi ini memuat
            // data keuangan dan bisa dibaca orang lain yang memegang perangkat.
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .build()

        manager.notify(entri.notifId, notifikasi)
    }

    private fun rupiah(nilai: Long): String =
        "Rp" + NumberFormat.getNumberInstance(Locale("in", "ID")).format(nilai)

    /**
     * Bank yang didukung. Paketnya yang diperiksa, bukan nama pengirim.
     *
     * Nama paket ditulis **persis** dan dibandingkan dengan `==`, bukan
     * `contains`: nama paket Android peka huruf besar-kecil (perhatikan huruf
     * B pada `digitalBanking`), dan mencocokkan sebagian akan membuka pintu
     * bagi aplikasi lain yang menamai dirinya mirip. Kalau salah satu bank
     * mengganti nama paketnya, pembacaan untuk bank itu berhenti tanpa pesan —
     * perbarui di sini, lalu pastikan nama paket aslinya lewat
     * `adb shell dumpsys notification` saat notifikasi bank itu muncul.
     */
    enum class Bank(val paket: String, val label: String) {
        JAGO("com.jago.digitalBanking", "Jago"),
        BRI("id.co.bri.brimo", "BRI"),
        ;

        companion object {
            fun dariPaket(paket: String): Bank? =
                entries.firstOrNull { it.paket == paket }
        }
    }
}

/**
 * Penafsir teks notifikasi bank.
 *
 * Contoh Jago: "Kamu telah membayar Rp 39.000 ke TIANLALA PAHLAWAN. Butuh
 * bantuan? Silakan Tanya Jago di 1500 746."
 *
 * Penafsir ini hanya menentukan nominal, arah, dan lawan transaksi. Pemetaan ke
 * dompet dan penyusunan formulir dikerjakan Dart, karena di sanalah daftar
 * dompet pengguna berada.
 */
internal object PenafsirBank {

    data class Hasil(
        val nominal: Long,
        val tipe: String,
        val lawan: String?,
        val ragu: Boolean,
    )

    const val KELUAR = "keluar"
    const val MASUK = "masuk"

    /** `Rp39.000`, `Rp 39.000`, `Rp50.000,00`. */
    private val POLA_NOMINAL = Regex("""Rp\.?\s?(\d[\d.,]*)""", RegexOption.IGNORE_CASE)

    /** Awalan yang menandakan angka sesudahnya adalah saldo, bukan nominal. */
    private val PENANDA_SALDO = listOf("saldo")

    /** Awalan yang membuat "nama lawan" sebenarnya bukan nama orang atau toko. */
    private val AWALAN_BUKAN_LAWAN = listOf("rekening", "akun", "nomor")

    /** Deret angka panjang menandakan nomor rekening, bukan nama. */
    private val ANGKA_PANJANG = Regex("""\d{6,}""")

    private val KATA_KELUAR = listOf(
        "membayar", "pembayaran", "debit", "keluar", "penarikan", "tarik tunai",
        "mengirim", "transfer ke", "belanja", "bayar",
    )
    private val KATA_MASUK = listOf("menerima", "diterima", "kredit", "masuk")

    /**
     * Kata yang menyebut tindakan menambah saldo, bukan arah uang.
     *
     * "Top up" muncul di dua arah yang berlawanan: menambah saldo e-wallet
     * memakai uang dari rekening ini (keluar), sedangkan top up rekening ini
     * dari bank lain berarti uang masuk. Arahnya dibaca dari kata depan.
     */
    private val KATA_TAMBAH_SALDO =
        listOf("top up", "topup", "isi saldo", "tambah saldo")

    fun tafsir(judul: String, teks: String): Hasil? {
        val gabung = "$judul $teks".trim()
        val nominal = nominalDari(gabung) ?: return null
        if (nominal <= 0L) return null

        val arah = arahDari(gabung.lowercase(Locale.ROOT))
        val tipe = if (arah == true) MASUK else KELUAR

        return Hasil(
            nominal = nominal,
            tipe = tipe,
            lawan = lawanDari(teks, tipe),
            // Tanpa arah yang pasti, transaksi tetap ditawarkan sebagai
            // pengeluaran tetapi ditandai ragu supaya pengguna memeriksanya.
            ragu = arah == null,
        )
    }

    /** `true` bila uang masuk, `false` bila keluar, `null` bila tidak pasti. */
    private fun arahDari(hurufKecil: String): Boolean? {
        val keluar = kataTerawal(hurufKecil, KATA_KELUAR)
        val masuk = kataTerawal(hurufKecil, KATA_MASUK)

        // Kata yang menyebut arah secara langsung selalu menang, dan yang lebih
        // awal didahulukan karena satu notifikasi bisa memuat keduanya.
        if (masuk != null && (keluar == null || masuk < keluar)) return true
        if (keluar != null) return false

        if (KATA_TAMBAH_SALDO.none { hurufKecil.contains(it) }) return null

        val ke = hurufKecil.contains(" ke ")
        val dari = hurufKecil.contains(" dari ")
        if (ke == dari) return null
        return dari
    }

    /** Posisi kemunculan paling awal dari daftar kata, atau `null`. */
    private fun kataTerawal(teks: String, kata: List<String>): Int? =
        kata.mapNotNull { kunci ->
            val posisi = teks.indexOf(kunci)
            if (posisi < 0) null else posisi
        }.minOrNull()

    /**
     * Rupiah tidak memakai desimal, jadi bagian sebelum koma diambil dan titik
     * ribuan dibuang. "39.000" → 39000, "50.000,00" → 50000.
     *
     * Angka yang didahului kata "saldo" dilewati karena itu bukan nominal
     * transaksi; notifikasi BRI bisa memuat keduanya.
     */
    private fun nominalDari(teks: String): Long? {
        for (cocok in POLA_NOMINAL.findAll(teks)) {
            val awal = cocok.range.first
            val sebelum = teks.substring((awal - 24).coerceAtLeast(0), awal)
                .lowercase(Locale.ROOT)
            if (PENANDA_SALDO.any { sebelum.contains(it) }) continue

            val angka = cocok.groupValues[1].substringBefore(',').replace(".", "")
            return angka.toLongOrNull()
        }
        return null
    }

    /**
     * Nama lawan transaksi, dipakai sebagai catatan awal formulir.
     *
     * Diambil dari "ke …" atau "dari …" sampai tanda baca pertama, karena
     * setelah itu biasanya kalimat bantuan bank. Nama yang ternyata nomor
     * rekening dikosongkan.
     */
    private fun lawanDari(teks: String, tipe: String): String? {
        val penanda = if (tipe == MASUK) {
            listOf(" dari ", " ke ")
        } else {
            listOf(" ke ", " kepada ")
        }

        for (p in penanda) {
            val potong = teks.substringAfter(p, "")
            if (potong.isBlank()) continue

            val nama = potong.substringBefore('.').substringBefore(',').trim()
            if (nama.isEmpty()) continue
            if (AWALAN_BUKAN_LAWAN.any { nama.lowercase(Locale.ROOT).startsWith(it) }) continue
            if (ANGKA_PANJANG.containsMatchIn(nama)) continue
            return nama.take(80)
        }
        return null
    }
}

/** Penanda yang dipakai bersama layanan ini dan sisi Dart. */
internal object PreferensiBank {
    const val KUNCI_AKTIF = "w_baca_bank"
    const val KUNCI_KANDIDAT = "w_kandidat_bank"
    const val KUNCI_URUT = "w_urut_bank"
    const val KUNCI_DEBUG = "w_debug"
    const val KUNCI_LOG = "w_log_bank"
    private const val BATAS_BARIS_LOG = 20
    private const val BATAS_KANDIDAT = 10
    private const val ID_NOTIF_AWAL = 8000

    /** Kandidat yang baru disimpan, lengkap dengan id notifikasinya. */
    data class KandidatBaru(val id: String, val notifId: Int)

    fun aktif(context: Context): Boolean =
        HomeWidgetPlugin.getData(context).getString(KUNCI_AKTIF, "0") == "1"

    /**
     * Catatan aktivitas untuk `debug.log`, ditulis saat aplikasi tidak berjalan.
     *
     * Layanan ini hidup tanpa mesin Flutter, jadi barisnya dititipkan ke
     * penyimpanan widget lalu dibaca Dart saat aplikasi dibuka. Hanya nama bank
     * dan hasil tafsir yang dicatat — nominal dan isi pesan tidak pernah masuk.
     */
    fun catatLog(context: Context, pesan: String) {
        val data = HomeWidgetPlugin.getData(context)
        if (data.getString(KUNCI_DEBUG, "0") != "1") return
        val jam = SimpleDateFormat("HH:mm:ss", Locale.ROOT).format(Date())
        val lama = data.getString(KUNCI_LOG, "").orEmpty()
        val baris = (
            lama.split('\n').filter { it.isNotBlank() } + "$jam $pesan"
            ).takeLast(BATAS_BARIS_LOG)
        data.edit().putString(KUNCI_LOG, baris.joinToString("\n")).apply()
    }

    /**
     * Menyimpan kandidat transaksi untuk dibaca Dart.
     *
     * Hanya hasil tafsir yang disimpan — **bukan** teks notifikasi aslinya.
     * Penyimpanan ini berkas biasa (bukan terenkripsi), sedangkan teks
     * notifikasi bank memuat nama lawan transaksi dan kalimat lengkapnya; yang
     * dibutuhkan formulir cuma nominal, arah, dan nama lawan.
     */
    fun simpanKandidat(
        context: Context,
        bank: NotifikasiBankService.Bank,
        hasil: PenafsirBank.Hasil,
    ): KandidatBaru {
        val data = HomeWidgetPlugin.getData(context)
        val daftar = bacaDaftar(data)
        val urut = data.getInt(KUNCI_URUT, 0) + 1
        val id = "${System.currentTimeMillis()}-$urut"
        val notifId = ID_NOTIF_AWAL + (urut % 1000)

        daftar.put(
            JSONObject().apply {
                put("id", id)
                put("notif", notifId)
                put("aplikasi", bank.label)
                put("nominal", hasil.nominal)
                put("tipe", hasil.tipe)
                put("ragu", hasil.ragu)
                put("lawan", hasil.lawan.orEmpty())
                put("waktu", System.currentTimeMillis())
            },
        )

        // Antrean dibatasi supaya penyimpanan tidak tumbuh tanpa henti;
        // notifikasi tertua ikut dibatalkan agar tidak menunjuk kandidat yang
        // sudah dibuang.
        while (daftar.length() > BATAS_KANDIDAT) {
            val lama = daftar.getJSONObject(0)
            val notifLama = lama.optInt("notif", 0)
            if (notifLama > 0) {
                NotificationManagerCompat.from(context).cancel(notifLama)
            }
            daftar.remove(0)
        }

        data.edit()
            .putString(KUNCI_KANDIDAT, daftar.toString())
            .putInt(KUNCI_URUT, urut)
            .apply()
        return KandidatBaru(id = id, notifId = notifId)
    }

    /** Antrean kandidat yang tersimpan; format lama (satu objek) diadopsi. */
    private fun bacaDaftar(data: SharedPreferences): JSONArray {
        val mentah = data.getString(KUNCI_KANDIDAT, null) ?: return JSONArray()
        return try {
            val bersih = mentah.trim()
            if (bersih.startsWith("[")) {
                JSONArray(bersih)
            } else {
                JSONArray().put(JSONObject(bersih))
            }
        } catch (_: JSONException) {
            JSONArray()
        }
    }
}

/** Nama kanal notifikasi Acisku untuk tawaran pencatatan. */
private const val KANAL = "acisku_bank"
