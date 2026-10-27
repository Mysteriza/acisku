package com.acisku.acisku

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.widget.Button
import android.widget.SeekBar
import android.widget.TextView

/**
 * Pengaturan transparansi widget, dibuka langsung dari layar utama.
 *
 * Dua jalan masuk:
 * - Saat widget baru dipasang, launcher memanggil activity ini sebagai
 *   `APPWIDGET_CONFIGURE`, jadi transparansi bisa langsung diatur.
 * - Kapan saja lewat tombol ⚙ di widget, atau "Ubah widget" pada launcher yang
 *   mendukung `reconfigurable`.
 */
class WidgetKonfigurasiActivity : Activity() {

    private var idWidget = AppWidgetManager.INVALID_APPWIDGET_ID

    private lateinit var label: TextView
    private lateinit var slider: SeekBar

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        // Hanya aplikasi ini dan peluncur (pemasangan/penyesuaian widget) yang
        // boleh membuka layar ini. Tanpa pemeriksaan, aplikasi lain bisa
        // mengubah transparansi widget pengguna sesuka hati.
        if (!dariSumberTepercaya()) {
            finish()
            return
        }

        setContentView(R.layout.widget_konfigurasi)

        idWidget = intent?.extras?.getInt(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        ) ?: AppWidgetManager.INVALID_APPWIDGET_ID

        // Batal secara default: kalau pengguna menutup layar tanpa menyimpan,
        // widget tidak jadi dipasang (perilaku standar APPWIDGET_CONFIGURE).
        setResult(RESULT_CANCELED)

        label = findViewById(R.id.konfigurasi_nilai)
        slider = findViewById(R.id.konfigurasi_slider)

        val awal = PreferensiWidget.transparansi(this)
        tampilkanNilai(awal)
        slider.progress = awal - PreferensiWidget.MINIMAL

        slider.setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
            override fun onProgressChanged(bar: SeekBar?, progress: Int, fromUser: Boolean) {
                tampilkanNilai(progress + PreferensiWidget.MINIMAL)
            }

            override fun onStartTrackingTouch(bar: SeekBar?) = Unit
            override fun onStopTrackingTouch(bar: SeekBar?) = Unit
        })

        findViewById<Button>(R.id.konfigurasi_simpan).setOnClickListener {
            val nilai = slider.progress + PreferensiWidget.MINIMAL
            PreferensiWidget.simpanTransparansi(this, nilai)
            AciskuWidgetProvider.perbaruiSemua(this)

            if (idWidget != AppWidgetManager.INVALID_APPWIDGET_ID) {
                setResult(
                    RESULT_OK,
                    Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, idWidget),
                )
            }
            finish()
        }

        findViewById<Button>(R.id.konfigurasi_batal).setOnClickListener {
            finish()
        }
    }

    private fun tampilkanNilai(persen: Int) {
        label.text = getString(R.string.widget_atribut_nilai, persen)
    }

    /**
     * `true` bila intent datang dari aplikasi ini sendiri atau dari peluncur.
     *
     * `launchedFromPackage` baru ada mulai Android 14; di versi lama
     * pemeriksaan dilewati agar layar ini tidak pernah gagal dibuka.
     */
    private fun dariSumberTepercaya(): Boolean {
        if (Build.VERSION.SDK_INT < 34) return true
        val pengirim = launchedFromPackage ?: return true
        return pengirim == packageName ||
            pengirim == "com.android.systemui" ||
            pengirim.contains("launcher")
    }
}
