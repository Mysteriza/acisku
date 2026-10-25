package com.acisku.acisku

import android.content.pm.PackageManager
import android.os.Build
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest

/**
 * Turunan `FlutterFragmentActivity`, bukan `FlutterActivity`, karena
 * `local_auth` memasang `BiometricPrompt` pada FragmentActivity. Dengan
 * `FlutterActivity` dialog sidik jari tidak pernah muncul dan `authenticate()`
 * gagal tanpa pesan.
 */
class MainActivity : FlutterFragmentActivity() {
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

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "acisku/diagnostik")
            .setMethodCallHandler { panggilan, hasil ->
                when (panggilan.method) {
                    "sidikJari" -> hasil.success(sidikJari())
                    else -> hasil.notImplemented()
                }
            }
    }

    /**
     * Sidik jari sertifikat yang benar-benar menandatangani APK ini.
     *
     * OAuth Android mencocokkan package name + SHA-1; bila salah satu tidak
     * sama dengan yang ada di Google Cloud Console, login gagal dengan kode
     * 28444. Angka ini ditampilkan di aplikasi supaya bisa disalin langsung.
     */
    private fun sidikJari(): Map<String, String> {
        val paket = packageName
        val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            packageManager.getPackageInfo(paket, PackageManager.GET_SIGNING_CERTIFICATES)
        } else {
            @Suppress("DEPRECATION")
            packageManager.getPackageInfo(paket, PackageManager.GET_SIGNATURES)
        }

        val sertifikat = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.signingInfo?.apkContentsSigners
                ?: info.signingInfo?.signingCertificateHistory
        } else {
            @Suppress("DEPRECATION")
            info.signatures
        }

        val utama = sertifikat?.firstOrNull()?.toByteArray()

        fun hex(algorithm: String): String {
            if (utama == null) return ""
            val digest = MessageDigest.getInstance(algorithm).digest(utama)
            return digest.joinToString(":") { byte -> "%02X".format(byte) }
        }

        return mapOf(
            "paket" to paket,
            "sha1" to hex("SHA-1"),
            "sha256" to hex("SHA-256"),
            "versi" to (info.versionName ?: ""),
        )
    }
}
