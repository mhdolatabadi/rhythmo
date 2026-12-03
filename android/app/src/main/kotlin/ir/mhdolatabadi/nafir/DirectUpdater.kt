package ir.mhdolatabadi.nafir

import android.app.Activity
import android.app.AlertDialog
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.view.View
import android.widget.ProgressBar
import androidx.core.content.FileProvider
import java.io.File
import java.io.IOException
import java.net.URL
import java.security.MessageDigest
import java.util.concurrent.Executors
import javax.net.ssl.HttpsURLConnection
import org.json.JSONObject

class DirectUpdateFileProvider : FileProvider()

/** The separately distributed APK is the only build with the installer provider. */
internal class DirectUpdater(private val activity: Activity) {
    private val authority = "${activity.packageName}.updates"
    val enabled: Boolean
        get() = activity.packageManager.resolveContentProvider(authority, 0) != null
    private val executor = Executors.newSingleThreadExecutor()
    private val preferences = activity.getSharedPreferences("direct_updates", Activity.MODE_PRIVATE)
    private var active = false
    private var checked = false
    private var offered: Release? = null
    private var waitingForPermission: File? = null
    private var dialog: AlertDialog? = null

    fun resume() {
        active = true
        waitingForPermission?.let { apk ->
            waitingForPermission = null
            if (canInstall()) install(apk) else askInstall(apk)
            return
        }
        offered?.let {
            offer(it)
            return
        }
        if (checked || !enabled) return
        checked = true
        executor.execute {
            val installed = activity.packageManager.getPackageInfo(activity.packageName, 0)
            @Suppress("DEPRECATION")
            val version = if (Build.VERSION.SDK_INT >= 28) installed.longVersionCode else installed.versionCode.toLong()
            val release = runCatching { readRelease(version) }.getOrNull()
            activity.runOnUiThread {
                if (!activity.isDestroyed && release != null &&
                    (release.version != preferences.getLong("dismissedVersion", 0) ||
                        System.currentTimeMillis() >= preferences.getLong("remindAfter", 0))
                ) {
                    offered = release
                    offer(release)
                }
            }
        }
    }

    fun pause() {
        active = false
    }

    fun close() {
        dialog?.dismiss()
        executor.shutdownNow()
    }

    private fun offer(release: Release) {
        if (!active || dialog?.isShowing == true) return
        dialog = AlertDialog.Builder(activity)
            .setTitle("نسخهٔ جدید ریتمو آماده است")
            .setMessage("نسخهٔ ${release.name} را دانلود و نصب کن.")
            .setPositiveButton("دانلود") { _, _ ->
                offered = null
                download(release)
            }
            .setNegativeButton("بعداً") { _, _ -> dismiss(release) }
            .setOnCancelListener { dismiss(release) }
            .showRtl()
    }

    private fun dismiss(release: Release) {
        offered = null
        preferences.edit()
            .putLong("dismissedVersion", release.version)
            .putLong("remindAfter", System.currentTimeMillis() + 24 * 60 * 60 * 1000)
            .apply()
    }

    private fun download(release: Release) {
        val progress = ProgressBar(activity, null, android.R.attr.progressBarStyleHorizontal).apply {
            max = 100
        }
        dialog = AlertDialog.Builder(activity)
            .setTitle("در حال دانلود به‌روزرسانی")
            .setView(progress)
            .setCancelable(false)
            .showRtl()
        executor.execute {
            val result = runCatching {
                val directory = File(activity.cacheDir, "direct-update")
                check(directory.isDirectory || directory.mkdirs())
                val apk = File(directory, "rhythmo.apk")
                val partial = File.createTempFile("update-", ".apk", directory)
                try {
                    val digest = MessageDigest.getInstance("SHA-256")
                    var received = 0L
                    var percent = -1
                    partial.outputStream().use { output ->
                        get(release.url) { input ->
                            val buffer = ByteArray(64 * 1024)
                            while (true) {
                                if (Thread.currentThread().isInterrupted) throw IOException("Download interrupted")
                                val read = input.read(buffer)
                                if (read < 0) break
                                received += read
                                check(received <= release.size)
                                digest.update(buffer, 0, read)
                                output.write(buffer, 0, read)
                                val current = (received * 100 / release.size).toInt()
                                if (current != percent) {
                                    percent = current
                                    activity.runOnUiThread { progress.progress = current }
                                }
                            }
                        }
                    }
                    check(received == release.size && digest.digest().toHex() == release.sha256)
                    @Suppress("DEPRECATION")
                    val info = activity.packageManager.getPackageArchiveInfo(partial.path, 0)
                        ?: throw IOException("Invalid APK")
                    @Suppress("DEPRECATION")
                    val version = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
                    check(info.packageName == activity.packageName && version == release.version)
                    check(partial.renameTo(apk))
                    apk
                } finally {
                    partial.delete()
                }
            }
            activity.runOnUiThread {
                if (!activity.isDestroyed) {
                    dialog?.dismiss()
                    result.fold(::askInstall) {
                        dialog = AlertDialog.Builder(activity)
                            .setTitle("دانلود به‌روزرسانی کامل نشد")
                            .setMessage("اتصال اینترنت را بررسی کن و دوباره تلاش کن.")
                            .setPositiveButton("تلاش دوباره") { _, _ -> download(release) }
                            .setNegativeButton("بعداً", null)
                            .showRtl()
                    }
                }
            }
        }
    }

    private fun askInstall(apk: File) {
        dialog = AlertDialog.Builder(activity)
            .setTitle("به‌روزرسانی آمادهٔ نصب است")
            .setMessage(if (canInstall()) "نصب را در پنجرهٔ اندروید تأیید کن." else "برای نصب، اجازهٔ نصب از ریتمو را در تنظیمات اندروید روشن کن.")
            .setPositiveButton(if (canInstall()) "نصب" else "باز کردن تنظیمات") { _, _ ->
                if (canInstall()) {
                    install(apk)
                } else {
                    val intent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:${activity.packageName}"))
                    if (runCatching { activity.startActivity(intent) }.isSuccess) {
                        waitingForPermission = apk
                    }
                }
            }
            .setNegativeButton("بعداً", null)
            .showRtl()
    }

    private fun canInstall(): Boolean =
        Build.VERSION.SDK_INT < 26 || activity.packageManager.canRequestPackageInstalls()

    private fun install(apk: File) {
        val uri = FileProvider.getUriForFile(activity, authority, apk)
        val intent = Intent(Intent.ACTION_VIEW)
            .setDataAndType(uri, "application/vnd.android.package-archive")
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        runCatching { activity.startActivity(intent) }.onFailure {
            dialog = AlertDialog.Builder(activity)
                .setTitle("نصب باز نشد")
                .setMessage("دوباره تلاش کن یا نسخهٔ اندروید را از وب‌سایت ریتمو بگیر.")
                .setPositiveButton("باشه", null)
                .showRtl()
        }
    }

    private fun AlertDialog.Builder.showRtl(): AlertDialog = show().also {
        it.window?.decorView?.layoutDirection = View.LAYOUT_DIRECTION_RTL
    }

    private data class Release(val version: Long, val name: String, val url: URL, val sha256: String, val size: Long)

    private fun readRelease(installed: Long): Release? = get(URL("$ROOT/releases/latest/download/android-update.json")) { input ->
        val buffer = ByteArray(4096)
        var used = 0
        while (used < buffer.size) {
            val read = input.read(buffer, used, buffer.size - used)
            if (read < 0) break
            used += read
        }
        check(used < buffer.size)
        val json = JSONObject(String(buffer, 0, used, Charsets.UTF_8))
        val version = json.getLong("versionCode")
        if (version <= installed) return@get null
        val name = "0.1.$version"
        val expectedUrl = "$ROOT/releases/download/v$name/rhythmo-android-direct.apk"
        val sha256 = json.getString("sha256")
        val size = json.getLong("sizeBytes")
        check(json.getString("versionName") == name && json.getString("apkUrl") == expectedUrl)
        check(sha256.matches(Regex("[a-f0-9]{64}")) && size in 1..MAX_APK_BYTES)
        Release(version, name, URL(expectedUrl), sha256, size)
    }

    private fun <T> get(url: URL, read: (java.io.InputStream) -> T): T {
        val connection = url.openConnection() as HttpsURLConnection
        connection.connectTimeout = 10_000
        connection.readTimeout = 20_000
        try {
            check(connection.responseCode == 200)
            return connection.inputStream.use(read)
        } finally {
            connection.disconnect()
        }
    }

    private fun ByteArray.toHex(): String = joinToString("") { "%02x".format(it) }

    private companion object {
        const val ROOT = "https://github.com/mhdolatabadi/rhythmo"
        const val MAX_APK_BYTES = 300L * 1024 * 1024
    }
}
