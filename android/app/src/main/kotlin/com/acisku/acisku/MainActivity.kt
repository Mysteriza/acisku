package com.acisku.acisku

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.provider.DocumentsContract
import androidx.core.app.NotificationManagerCompat
import es.antonborri.home_widget.HomeWidgetPlugin
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.IOException

/**
 * Derived from `FlutterFragmentActivity`, not `FlutterActivity`, because
 * `local_auth` installs `BiometricPrompt` on FragmentActivity. With
 * `FlutterActivity` fingerprint dialog never appears and `authenticate()`
 * failed without message.
 *
 * Two things added here because they can only be answered on the Android side:
 *
 * 1. Actions from home screen widgets. The “Record Transaction” button launches
 * this activity with URI `acisku://add`; That URI is logged to storage
 * belongs to `home_widget`, then Dart reads when the application framework is ready. Path
 * This is used so that the button's destination remains active even when the application is running
 * locked and the Home page has not been created.
 * 2. Notification permission status, without popping up a dialog. */
class MainActivity : FlutterFragmentActivity() {
    private var localBackupPickerResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        recordWidgetAction(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        // The new intent must be an activity intent, so that it reads
        // The plugin's `initiallyLaunchedFromHomeWidget` still sees it.
        setIntent(intent)
        recordWidgetAction(intent)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_LOCAL_FOLDER) return
        val pending = localBackupPickerResult ?: return
        localBackupPickerResult = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            pending.success(null)
            return
        }
        try {
            val granted = data.flags and (
                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                )
            val flags = if (granted == 0) {
                Intent.FLAG_GRANT_READ_URI_PERMISSION
            } else {
                granted
            }
            contentResolver.takePersistableUriPermission(uri, flags)
            pending.success(uri.toString())
        } catch (_: Exception) {
            pending.error("LOCAL_BACKUP", "Izin folder tidak dapat disimpan.", null)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            PERMISSION_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(
                    mapOf(
                        "notifications" to NotificationManagerCompat
                            .from(this)
                            .areNotificationsEnabled(),
                        // Notification access has no permission dialog; user
                        // provide it on the System settings screen.
                        "notificationAccess" to isNotificationAccessGranted(),
                    ),
                )
                "openNotificationAccess" -> {
                    result.success(openNotificationAccess())
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            LOCAL_BACKUP_CHANNEL,
        ).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "pickFolder" -> pickLocalFolder(result)
                    "folderName" -> result.success(
                        folderName(Uri.parse(call.argument<String>("uri") ?: "")),
                    )
                    "writeBackup" -> {
                        val uri = call.argument<String>("uri") ?: error("URI kosong.")
                        val fileName = call.argument<String>("fileName")
                            ?: error("Nama berkas kosong.")
                        val content = call.argument<String>("content")
                            ?: error("Isi cadangan kosong.")
                        background(result) { writeBackup(uri, fileName, content) }
                    }
                    "listBackups" -> {
                        val uri = call.argument<String>("uri") ?: error("URI kosong.")
                        background(result) { listBackups(uri) }
                    }
                    "readBackup" -> {
                        val uri = call.argument<String>("uri") ?: error("URI kosong.")
                        background(result) { readBackup(uri) }
                    }
                    "deleteBackup" -> {
                        val uri = call.argument<String>("uri") ?: error("URI kosong.")
                        background(result) {
                            DocumentsContract.deleteDocument(
                                contentResolver,
                                Uri.parse(uri),
                            )
                        }
                    }
                    else -> result.notImplemented()
                }
            } catch (_: Exception) {
                result.error("LOCAL_BACKUP", "Operasi folder gagal.", null)
            }
        }
    }

    /** Runs small document I/O off the UI thread and returns on the main thread. */
    private fun background(result: MethodChannel.Result, action: () -> Any?) {
        Thread {
            try {
                val value = action()
                runOnUiThread { result.success(value) }
            } catch (_: Exception) {
                runOnUiThread {
                    result.error("LOCAL_BACKUP", "Operasi folder gagal.", null)
                }
            }
        }.start()
    }

    private fun pickLocalFolder(result: MethodChannel.Result) {
        if (localBackupPickerResult != null) {
            result.error("LOCAL_BACKUP", "Pemilih folder sedang terbuka.", null)
            return
        }
        localBackupPickerResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
            addFlags(
                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
            )
        }
        try {
            startActivityForResult(intent, REQUEST_LOCAL_FOLDER)
        } catch (_: Exception) {
            localBackupPickerResult = null
            result.error("LOCAL_BACKUP", "Pemilih folder tidak bisa dibuka.", null)
        }
    }

    private fun treeDocumentUri(treeUri: Uri): Uri {
        val docId = DocumentsContract.getTreeDocumentId(treeUri)
        return DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
    }

    private fun folderName(uri: Uri): String? {
        if (uri.toString().isEmpty()) return null
        val docUri = treeDocumentUri(uri)
        return contentResolver.query(
            docUri,
            arrayOf(DocumentsContract.Document.COLUMN_DISPLAY_NAME),
            null,
            null,
            null,
        )?.use { cursor ->
            if (cursor.moveToFirst()) cursor.getString(0) else null
        }
    }

    private fun writeBackup(uriText: String, fileName: String, content: String): String {
        val treeUri = Uri.parse(uriText)
        val parent = treeDocumentUri(treeUri)
        val document = DocumentsContract.createDocument(
            contentResolver,
            parent,
            "application/json",
            fileName,
        ) ?: throw IOException("createDocument failed")
        val output = contentResolver.openOutputStream(document, "wt")
            ?: throw IOException("openOutputStream failed")
        output.use { stream ->
            stream.write(content.toByteArray(Charsets.UTF_8))
            stream.flush()
        }
        return document.toString()
    }

    private fun listBackups(uriText: String): List<Map<String, Any?>> {
        val treeUri = Uri.parse(uriText)
        val parentId = DocumentsContract.getTreeDocumentId(treeUri)
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(
            treeUri,
            parentId,
        )
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_LAST_MODIFIED,
            DocumentsContract.Document.COLUMN_SIZE,
        )
        val files = mutableListOf<Map<String, Any?>>()
        contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
            while (cursor.moveToNext()) {
                val name = cursor.getString(1) ?: continue
                if (!name.startsWith("acisku-backup-") || !name.endsWith(".json")) {
                    continue
                }
                val docId = cursor.getString(0) ?: continue
                val docUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                files.add(
                    mapOf(
                        "id" to docUri.toString(),
                        "name" to name,
                        "modified" to if (cursor.isNull(2)) 0L else cursor.getLong(2),
                        "size" to if (cursor.isNull(3)) null else cursor.getLong(3),
                    ),
                )
            }
        }
        return files
    }

    private fun readBackup(uriText: String): String {
        val uri = Uri.parse(uriText)
        val input = contentResolver.openInputStream(uri)
            ?: throw IOException("openInputStream failed")
        val out = ByteArrayOutputStream()
        input.use { stream ->
            val buffer = ByteArray(8192)
            var total = 0
            while (true) {
                val read = stream.read(buffer)
                if (read < 0) break
                total += read
                if (total > LIMIT_LOCAL_BACKUP_BYTES) {
                    throw IOException("backup too large")
                }
                out.write(buffer, 0, read)
            }
        }
        return out.toString(Charsets.UTF_8.name())
    }

    /** `true` if Acisku is listed in Settings → Notifications → Notification access. */
    private fun isNotificationAccessGranted(): Boolean {
        val isActive = NotificationManagerCompat.getEnabledListenerPackages(this)
        return isActive.contains(packageName)
    }

    /** Opens the system's notification access screen, or application settings. */
    private fun openNotificationAccess(): Boolean {
        val destination = Intent("android.settings.ACTION_NOTIFICATION_LISTENER_SETTINGS").apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        val fallback = Intent(
            android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            android.net.Uri.parse("package:$packageName"),
        ).apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) }

        return try {
            startActivity(destination)
            true
        } catch (_: Exception) {
            try {
                startActivity(fallback)
                true
            } catch (_: Exception) {
                false
            }
        }
    }

    /**
     * Logs actions from widgets or notifications to widget data storage.
     *
     * The value is read and immediately deleted by Dart, so one tap only
     * opens one form. The URI must carry the nonce belonging to this installation:
     * This activity is exported, so other applications can run it with
     * Custom URI when the URI is considered a command. */
    private fun recordWidgetAction(intent: Intent?) {
        val data = intent?.data ?: return
        if (!WidgetAction.isValid(this, data)) return
        val action = when (data.host) {
            "add" -> ACTION_ADD
            // Listing offer notification from BankNotificationService.
            "record-bank" -> ACTION_RECORD_BANK
            else -> return
        }
        val editor = HomeWidgetPlugin.getData(this).edit().putString(ACTION_KEY, action)
        val candidate = if (action == ACTION_RECORD_BANK) data.getQueryParameter("id") else null
        if (candidate.isNullOrEmpty()) {
            // Don't let the old ID stick to your next action.
            editor.remove(ACTION_CANDIDATE_KEY)
        } else {
            // Notifications carry their own candidate id, so tap on
            // old notifications don't pick up newer transactions.
            editor.putString(ACTION_CANDIDATE_KEY, candidate)
        }
        editor.apply()
    }

    companion object {
        const val PERMISSION_CHANNEL = "acisku/permission"
        const val LOCAL_BACKUP_CHANNEL = "acisku/local_backup"
        private const val REQUEST_LOCAL_FOLDER = 4701
        private const val LIMIT_LOCAL_BACKUP_BYTES = 16 * 1024 * 1024

        /** The same key Dart reads via `HomeWidget.getWidgetData`. */
        const val ACTION_KEY = "w_action"
        const val ACTION_CANDIDATE_KEY = "w_action_candidate"
        const val ACTION_ADD = "add"
        const val ACTION_RECORD_BANK = "record_bank"
    }
}
