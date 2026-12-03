package ir.mhdolatabadi.nafir

import android.app.Activity
import android.app.AlertDialog
import android.os.Build
import android.view.View
import com.farsitel.bazaar.updater.BazaarUpdater
import com.farsitel.bazaar.updater.NewVersionState

/** Offers updates for installs attributed to Cafe Bazaar. Bazaar owns installation. */
internal class BazaarAppUpdater(private val activity: Activity) {
    private var active = false
    private var checked = false
    private var pending: NewVersionState? = null
    private var dialog: AlertDialog? = null

    fun resume() {
        active = true
        showPending()
        if (checked || !installedByBazaar()) return
        checked = true
        BazaarUpdater.getNewVersionState(activity) { result ->
            when (val state = result.getState()) {
                NewVersionState.NEW_VERSION_AVAILABLE,
                NewVersionState.NEW_VERSION_DOWNLOADED -> offer(state)

                // Older versions of Bazaar still support the legacy availability check.
                NewVersionState.UNKNOWN -> BazaarUpdater.getLastUpdateState(activity) { legacy ->
                    if (legacy.isUpdateNeeded()) offer(NewVersionState.NEW_VERSION_AVAILABLE)
                }

                NewVersionState.NO_NEW_VERSION -> Unit
            }
        }
    }

    fun pause() {
        active = false
    }

    fun close() {
        active = false
        dialog?.dismiss()
    }

    @Suppress("DEPRECATION")
    private fun installedByBazaar(): Boolean = runCatching {
        val packages = activity.packageManager
        val installer = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            packages.getInstallSourceInfo(activity.packageName).installingPackageName
        } else {
            packages.getInstallerPackageName(activity.packageName)
        }
        installer == "com.farsitel.bazaar"
    }.getOrDefault(false)

    private fun offer(state: NewVersionState) = activity.runOnUiThread {
        if (!activity.isFinishing && !activity.isDestroyed) {
            pending = state
            showPending()
        }
    }

    private fun showPending() {
        if (!active || activity.isFinishing || activity.isDestroyed || dialog?.isShowing == true) return
        val state = pending ?: return
        pending = null
        val downloaded = state == NewVersionState.NEW_VERSION_DOWNLOADED
        dialog = AlertDialog.Builder(activity)
            .setTitle("نسخهٔ جدید ریتمو در بازار")
            .setMessage(
                if (downloaded) "بازار به‌روزرسانی را دانلود کرده. نصب را تأیید کن."
                else "می‌تونی به‌روزرسانی رو با بازار شروع کنی.",
            )
            .setPositiveButton(if (downloaded) "نصب" else "به‌روزرسانی") { _, _ ->
                if (downloaded) {
                    BazaarUpdater.installDownloadedUpdate(activity) { result ->
                        if (!result.isSuccess()) activity.runOnUiThread {
                            if (active && !activity.isFinishing && !activity.isDestroyed) {
                                BazaarUpdater.updateApplication(activity)
                            }
                        }
                    }
                } else {
                    BazaarUpdater.updateApplication(activity)
                }
            }
            .setNegativeButton("بعداً", null)
            .show()
            .also { it.window?.decorView?.layoutDirection = View.LAYOUT_DIRECTION_RTL }
    }
}
