package dz.iterra.iterra

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Answers lib/core/notifications/phone_notifications.dart: may Iterra show
 * notifications on this phone, ask once, and open the phone's settings.
 *
 * Firebase only says yes or no. The app also has to know whether the person
 * was never asked (then Android's own dialog can be shown) or refused (then
 * asking again shows nothing, and only the settings can change it).
 */
class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private var askedAt = 0L

    private val prefs get() = getSharedPreferences("iterra_notifications", Context.MODE_PRIVATE)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dz.iterra/notifications").setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(status())
                "request" -> request(result)
                "openSettings" -> result.success(openSettings())
                else -> result.notImplemented()
            }
        }
    }

    private fun status(): String {
        if (NotificationManagerCompat.from(this).areNotificationsEnabled()) return "granted"
        // Before Android 13 there is no dialog: they were turned off by hand.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return "denied"
        // The permission is there, so the switch in the settings is off.
        if (checkSelfPermission(PERMISSION) == PackageManager.PERMISSION_GRANTED) return "denied"
        val refused = shouldShowRequestPermissionRationale(PERMISSION) || prefs.getBoolean(REFUSED, false)
        return if (refused) "denied" else "notAsked"
    }

    private fun request(result: MethodChannel.Result) {
        if (status() != "notAsked" || pending != null) return result.success(status())
        pending = result
        askedAt = SystemClock.elapsedRealtime()
        ActivityCompat.requestPermissions(this, arrayOf(PERMISSION), REQUEST)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST) return
        val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
        // A dialog that was closed without an answer can be shown again. An
        // answer that comes at once means that Android no longer shows it.
        val answered = shouldShowRequestPermissionRationale(PERMISSION) || SystemClock.elapsedRealtime() - askedAt < 400
        prefs.edit().putBoolean(REFUSED, !granted && answered).apply()
        pending?.success(status())
        pending = null
    }

    private fun openSettings(): Boolean {
        val page = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null))
        }
        return runCatching { startActivity(page.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }.isSuccess
    }

    private companion object {
        const val PERMISSION = Manifest.permission.POST_NOTIFICATIONS
        const val REQUEST = 4107
        const val REFUSED = "refused"
    }
}
