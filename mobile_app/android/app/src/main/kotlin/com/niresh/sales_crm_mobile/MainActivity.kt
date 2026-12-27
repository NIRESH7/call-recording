package com.niresh.sales_crm_mobile

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.niresh.sales_crm/call"
    private var methodChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)

        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "startDirectCallAndRecord" -> {
                    val leadId = call.argument<Int>("leadId") ?: 0
                    val leadName = call.argument<String>("leadName") ?: ""
                    val phone = call.argument<String>("phone") ?: ""
                    val audioMode = call.argument<String>("audioMode") ?: CallRecordingService.MODE_RAW_BOOST

                    // 1. Start foreground call-recording & call-state watcher service
                    val svcIntent = Intent(this, CallRecordingService::class.java).apply {
                        putExtra(CallRecordingService.EXTRA_LEAD_ID, leadId)
                        putExtra(CallRecordingService.EXTRA_LEAD_NAME, leadName)
                        putExtra(CallRecordingService.EXTRA_PHONE, phone)
                        putExtra(CallRecordingService.EXTRA_AUDIO_MODE, audioMode)
                    }
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startForegroundService(svcIntent)
                    } else {
                        startService(svcIntent)
                    }

                    // 2. Place DIRECT cellular call (ACTION_CALL — skips call picker!)
                    val callIntent = Intent(Intent.ACTION_CALL, Uri.parse("tel:$phone"))
                    startActivity(callIntent)
                    result.success(true)
                }

                "isAccessibilityEnabled" -> {
                    val enabledServices = Settings.Secure.getString(
                        contentResolver,
                        Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
                    ) ?: ""
                    val isEnabled = enabledServices.contains(packageName)
                    result.success(isEnabled)
                }

                "openAccessibilitySettings" -> {
                    startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                    result.success(true)
                }

                "hasOverlayPermission" -> {
                    val canDraw = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        Settings.canDrawOverlays(this)
                    } else {
                        true
                    }
                    result.success(canDraw)
                }

                "requestOverlayPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
                        val i = Intent(
                            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                            Uri.parse("package:$packageName")
                        )
                        startActivity(i)
                    }
                    result.success(true)
                }

                "hasStoragePermission" -> {
                    val granted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                        Environment.isExternalStorageManager()
                    } else {
                        ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.READ_EXTERNAL_STORAGE
                        ) == PackageManager.PERMISSION_GRANTED
                    }
                    result.success(granted)
                }

                "requestStoragePermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                        if (!Environment.isExternalStorageManager()) {
                            try {
                                val i = Intent(
                                    Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
                                    Uri.parse("package:$packageName")
                                )
                                startActivity(i)
                            } catch (_: Exception) {
                                startActivity(Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION))
                            }
                        }
                    } else {
                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(Manifest.permission.READ_EXTERNAL_STORAGE),
                            2002
                        )
                    }
                    result.success(true)
                }

                "getWirelessAdbStatus" -> {
                    val supported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.R
                    val paired = supported && getSharedPreferences("sales_crm_adb", MODE_PRIVATE)
                        .getBoolean("paired", false)
                    if (!paired) {
                        result.success(mapOf("supported" to supported, "paired" to false, "connected" to false))
                    } else {
                        thread(start = true) {
                            val connected = try {
                                LocalAdbManager.getInstance(this).tryAutoConnect()
                            } catch (_: Exception) {
                                false
                            }
                            Handler(Looper.getMainLooper()).post {
                                result.success(mapOf("supported" to supported, "paired" to true, "connected" to connected))
                            }
                        }
                    }
                }

                "pairWirelessAdb" -> {
                    val port = call.argument<Int>("port") ?: 0
                    val code = call.argument<String>("code") ?: ""
                    thread(start = true) {
                        val (ok, msg) = try {
                            LocalAdbManager.getInstance(this).pairAndConnect(port, code)
                        } catch (e: Exception) {
                            Pair(false, "Init error: ${e.message ?: e.javaClass.simpleName}")
                        }
                        Handler(Looper.getMainLooper()).post {
                            result.success(mapOf("success" to ok, "message" to msg))
                        }
                    }
                }

                "openDeveloperOptions" -> {
                    try {
                        startActivity(Intent(Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS))
                    } catch (_: Exception) {
                        startActivity(Intent(Settings.ACTION_SETTINGS))
                    }
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.action == CallRecordingService.ACTION_CALL_FINISHED) {
            val payload = mapOf(
                "leadId" to intent.getIntExtra(CallRecordingService.EXTRA_LEAD_ID, 0),
                "leadName" to (intent.getStringExtra(CallRecordingService.EXTRA_LEAD_NAME) ?: ""),
                "phone" to (intent.getStringExtra(CallRecordingService.EXTRA_PHONE) ?: ""),
                "audioPath" to (intent.getStringExtra(CallRecordingService.EXTRA_AUDIO_PATH) ?: ""),
                "durationSeconds" to intent.getIntExtra(CallRecordingService.EXTRA_DURATION, 0)
            )
            methodChannel?.invokeMethod("onCallCompleted", payload)
        }
    }
}
