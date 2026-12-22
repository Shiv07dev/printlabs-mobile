package com.printlabs.mobile

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import com.google.firebase.FirebaseApp
import com.google.firebase.messaging.FirebaseMessaging
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var permissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        OrderMessagingService.createChannel(this)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "printlabs/links").setMethodCallHandler { call, result ->
            if (call.method != "openPrivacy") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            try {
                startActivity(Intent(Intent.ACTION_VIEW,
                    Uri.parse("https://printlabs-backend.onrender.com/privacy")))
                result.success(null)
            } catch (error: Exception) {
                result.error("browser", "Unable to open the privacy policy.", null)
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "printlabs/push").setMethodCallHandler { call, result ->
            if (call.method != "token") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            if (FirebaseApp.getApps(this).isEmpty() && FirebaseApp.initializeApp(this) == null) {
                result.error("unavailable", "Remote notifications are not configured for this build. Add the matching Android google-services.json before building.", null)
                return@setMethodCallHandler
            }
            if (Build.VERSION.SDK_INT >= 33 &&
                checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                if (call.argument<Boolean>("prompt") != true) {
                    result.success(null)
                } else if (permissionResult == null) {
                    permissionResult = result
                    requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), notificationRequest)
                } else {
                    result.error("busy", "A notification permission request is already open.", null)
                }
            } else {
                sendToken(result)
            }
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != notificationRequest) return
        val result = permissionResult ?: return
        permissionResult = null
        if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) sendToken(result)
        else result.success(null)
    }

    private fun sendToken(result: MethodChannel.Result) {
        FirebaseMessaging.getInstance().token.addOnCompleteListener { task ->
            if (task.isSuccessful) result.success(task.result)
            else result.error("token", "A notification token could not be retrieved.", null)
        }
    }

    companion object {
        private const val notificationRequest = 2001
    }
}
