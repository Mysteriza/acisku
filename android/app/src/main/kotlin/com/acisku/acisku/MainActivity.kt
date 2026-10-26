package com.acisku.acisku

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import android.view.WindowManager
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
                    ),
                )
                else -> hasil.notImplemented()
            }
        }
    }

    /**
     * Cuplikan layar di daftar aplikasi terbaru bisa membocorkan saldo, jadi
     * jendela ditandai aman selama aplikasi tidak di depan. Tangkapan layar
     * saat aplikasi terbuka tetap diizinkan agar pengguna bisa membagikan
     * laporannya sendiri.
     */
    override fun onResume() {
        super.onResume()
        aturLayarAman(false)
    }

    override fun onPause() {
        aturLayarAman(true)
        super.onPause()
    }

    private fun aturLayarAman(aman: Boolean) {
        if (aman) {
            window.setFlags(
                WindowManager.LayoutParams.FLAG_SECURE,
                WindowManager.LayoutParams.FLAG_SECURE,
            )
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    /**
     * Mencatat aksi dari widget ke penyimpanan data widget.
     *
     * Nilainya dibaca dan langsung dihapus oleh Dart, jadi satu ketukan hanya
     * membuka satu formulir.
     */
    private fun catatAksiWidget(intent: Intent?) {
        val data = intent?.data ?: return
        if (data.scheme != SKEMA_AKSI) return
        val aksi = when (data.host) {
            "add" -> AKSI_TAMBAH
            else -> return
        }
        HomeWidgetPlugin.getData(this).edit().putString(KUNCI_AKSI, aksi).apply()
    }

    companion object {
        const val KANAL_IZIN = "acisku/izin"

        /** Kunci yang sama dibaca Dart lewat `HomeWidget.getWidgetData`. */
        const val KUNCI_AKSI = "w_aksi"
        const val AKSI_TAMBAH = "tambah"
        private const val SKEMA_AKSI = "acisku"
    }
}
