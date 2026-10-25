package com.acisku.acisku

import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity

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
}
