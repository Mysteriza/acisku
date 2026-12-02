package com.acisku.acisku

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import es.antonborri.home_widget.HomeWidgetPlugin
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Turunan `FlutterFragmentActivity`, bukan `FlutterActivity`, karena
 * `local_auth` memasang `BiometricPrompt` pada FragmentActivity. Dengan
 * `FlutterActivity` dialog sidik jari tidak pernah muncul dan `authenticate()`
 * gagal tanpa pesan.
 *
 * Dua hal ditambahkan di sini karena hanya bisa dijawab sisi Android:
 *
 * 1. Aksi dari widget layar utama. Tombol "Catat Transaksi" meluncurkan
 *    aktivitas ini dengan URI `acisku://add`; URI itu dicatat ke penyimpanan
 *    milik `home_widget`, lalu dibaca Dart saat kerangka aplikasi siap. Jalur
 *    ini dipakai supaya tujuan tombol tetap sampai walau aplikasi sedang
 *    terkunci dan halaman Beranda belum terbentuk.
 * 2. Status izin notifikasi dan mikrofon, tanpa memunculkan dialog.
 */
class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        catatAksiWidget(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        // Intent baru harus menjadi intent aktivitas, supaya pembacaan
        // `initiallyLaunchedFromHomeWidget` milik plugin tetap melihatnya.
        setIntent(intent)
        catatAksiWidget(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            KANAL_IZIN,
        ).setMethodCallHandler { panggilan, hasil ->
            when (panggilan.method) {
                "status" -> hasil.success(
                    mapOf(
                        "notifikasi" to NotificationManagerCompat
                            .from(this)
                            .areNotificationsEnabled(),
                        "mikrofon" to (
                            ContextCompat.checkSelfPermission(
                                this,
                                Manifest.permission.RECORD_AUDIO,
                            ) == PackageManager.PERMISSION_GRANTED
                        ),
                        // Akses notifikasi tidak punya dialog izin; pengguna
                        // memberikannya di layar Pengaturan sistem.
                        "aksesNotifikasi" to aksesNotifikasiDiberikan(),
                    ),
                )
                "bukaAksesNotifikasi" -> {
                    hasil.success(bukaAksesNotifikasi())
                }
                // Membuka layar pengaturan Voice input milik HP, tempat bahasa
                // pengenalan suara diatur dan paket bahasanya diunduh.
                "bukaPengaturanSuara" -> {
                    hasil.success(bukaPengaturanSuara())
                }
                else -> hasil.notImplemented()
            }
        }
    }

    /** `true` bila Acisku terdaftar di Pengaturan → Notifikasi → Akses notifikasi. */
    private fun aksesNotifikasiDiberikan(): Boolean {
        val aktif = NotificationManagerCompat.getEnabledListenerPackages(this)
        return aktif.contains(packageName)
    }

    /** Membuka layar akses notifikasi milik sistem, atau pengaturan aplikasi. */
    private fun bukaAksesNotifikasi(): Boolean {
        val tujuan = Intent("android.settings.ACTION_NOTIFICATION_LISTENER_SETTINGS").apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        val cadangan = Intent(
            android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            android.net.Uri.parse("package:$packageName"),
        ).apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) }

        return try {
            startActivity(tujuan)
            true
        } catch (_: Exception) {
            try {
                startActivity(cadangan)
                true
            } catch (_: Exception) {
                false
            }
        }
    }

    /**
     * Membuka layar **Voice input** milik HP.
     *
     * Urutannya: aksi khas Samsung (`samsung.voiceinput.action`), lalu aksi
     * standar Android (`android.settings.VOICE_INPUT_SETTINGS`), lalu pengaturan
     * aplikasi ini. Layar itulah tempat bahasa pengenalan suara dipilih dan
     * paket bahasanya diunduh — bukan sesuatu yang bisa diatur dari dalam
     * aplikasi.
     *
     * Aksi Samsung adalah nama bebas, bukan aksi sistem, sehingga aplikasi lain
     * bisa mendaftarkannya. Karena itu tujuannya diperiksa lebih dulu: hanya
     * aplikasi pengaturan sistem yang boleh dibuka dari sini.
     */
    private fun bukaPengaturanSuara(): Boolean {
        val calon = listOf(
            Intent("samsung.voiceinput.action.GLOBAL_VOICE_INPUT_SETTINGS"),
            Intent(android.provider.Settings.ACTION_VOICE_INPUT_SETTINGS),
            Intent(
                android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                android.net.Uri.parse("package:$packageName"),
            ),
        )

        for (intent in calon) {
            val tujuan = intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            val paket = tujuan.resolveActivity(packageManager)?.packageName
            if (paket == null || PAKET_PENGATURAN.none { paket.startsWith(it) }) continue
            try {
                startActivity(tujuan)
                return true
            } catch (_: Exception) {
                // Coba jalan masuk berikutnya.
            }
        }
        return false
    }

    /**
     * Mencatat aksi dari widget atau notifikasi ke penyimpanan data widget.
     *
     * Nilainya dibaca dan langsung dihapus oleh Dart, jadi satu ketukan hanya
     * membuka satu formulir. URI wajib membawa nonce milik instalasi ini:
     * aktivitas ini diekspor, sehingga aplikasi lain bisa menjalankannya dengan
     * URI buatan sendiri bila URI dianggap sebagai perintah.
     */
    private fun catatAksiWidget(intent: Intent?) {
        val data = intent?.data ?: return
        if (!AksiWidget.sah(this, data)) return
        val aksi = when (data.host) {
            "add" -> AKSI_TAMBAH
            // Notifikasi tawaran pencatatan dari NotifikasiBankService.
            "catat-bank" -> AKSI_CATAT_BANK
            else -> return
        }
        val editor = HomeWidgetPlugin.getData(this).edit().putString(KUNCI_AKSI, aksi)
        val kandidat = if (aksi == AKSI_CATAT_BANK) data.getQueryParameter("k") else null
        if (kandidat.isNullOrEmpty()) {
            // Jangan biarkan id lama menempel pada aksi berikutnya.
            editor.remove(KUNCI_AKSI_KANDIDAT)
        } else {
            // Notifikasi membawa id kandidatnya sendiri, jadi ketukan pada
            // notifikasi lama tidak mengambil transaksi yang lebih baru.
            editor.putString(KUNCI_AKSI_KANDIDAT, kandidat)
        }
        editor.apply()
    }

    companion object {
        const val KANAL_IZIN = "acisku/izin"

        /** Kunci yang sama dibaca Dart lewat `HomeWidget.getWidgetData`. */
        const val KUNCI_AKSI = "w_aksi"
        const val KUNCI_AKSI_KANDIDAT = "w_aksi_kandidat"
        const val AKSI_TAMBAH = "tambah"
        const val AKSI_CATAT_BANK = "catatBank"

        /** Paket aplikasi pengaturan yang boleh dibuka dari Acisku. */
        private val PAKET_PENGATURAN = listOf(
            "com.android.settings",
            "com.samsung.android.settings",
        )
    }
}
