package com.niresh.sales_crm_mobile

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioManager
import android.media.MediaRecorder
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.telephony.PhoneStateListener
import android.telephony.TelephonyManager
import java.io.File

class CallRecordingService : Service() {
    companion object {
        const val CHANNEL_ID = "sales_crm_call_recording"
        const val NOTIF_ID = 4001
        const val EXTRA_LEAD_ID = "leadId"
        const val EXTRA_LEAD_NAME = "leadName"
        const val EXTRA_PHONE = "phone"
        const val EXTRA_AUDIO_PATH = "audioPath"
        const val EXTRA_DURATION = "durationSeconds"
        const val ACTION_CALL_FINISHED = "com.niresh.sales_crm_mobile.CALL_FINISHED"
    }

    private var recorder: MediaRecorder? = null
    private var outputFile: File? = null
    private var leadId: Int = 0
    private var leadName: String = ""
    private var phone: String = ""
    private var startTimeMs: Long = 0L
    private var sawOffHook: Boolean = false
    private var recordingStarted: Boolean = false
    private var finished: Boolean = false

    private var telephonyManager: TelephonyManager? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    private val waitForInCallMode = object : Runnable {
        override fun run() {
            if (finished || recordingStarted) return
            val audio = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            val mode = audio?.mode ?: AudioManager.MODE_NORMAL
            if (sawOffHook && (mode == AudioManager.MODE_IN_CALL || mode == AudioManager.MODE_IN_COMMUNICATION)) {
                // Give Android's telephony audio HAL 400ms to finish routing, then start VOICE_RECOGNITION
                // using the active AccessibilityService context so Android 10+ shares mic audio instead of muting!
                mainHandler.postDelayed({
                    if (!finished && !recordingStarted) {
                        startRecordingAudio()
                    }
                }, 400)
            } else {
                mainHandler.postDelayed(this, 300)
            }
        }
    }

    @Suppress("DEPRECATION")
    private val phoneStateListener = object : PhoneStateListener() {
        override fun onCallStateChanged(state: Int, phoneNumber: String?) {
            when (state) {
                TelephonyManager.CALL_STATE_OFFHOOK -> {
                    sawOffHook = true
                    if (!recordingStarted) {
                        mainHandler.removeCallbacks(waitForInCallMode)
                        mainHandler.post(waitForInCallMode)
                    }
                }
                TelephonyManager.CALL_STATE_IDLE -> {
                    if (sawOffHook && !finished) {
                        finishCallAndReturnToApp()
                    }
                }
            }
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        leadId = intent?.getIntExtra(EXTRA_LEAD_ID, 0) ?: 0
        leadName = intent?.getStringExtra(EXTRA_LEAD_NAME) ?: ""
        phone = intent?.getStringExtra(EXTRA_PHONE) ?: ""
        sawOffHook = false
        recordingStarted = false
        finished = false
        startTimeMs = System.currentTimeMillis()

        createNotificationChannel()
        val notif = buildNotification("Calling $leadName ($phone)...")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTIF_ID, notif, ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE)
        } else {
            startForeground(NOTIF_ID, notif)
        }

        // Wait for CALL_STATE_OFFHOOK + MODE_IN_CALL before starting MediaRecorder
        // (starting before MODE_IN_CALL causes Android 10+ to silence the recorder once the call connects).
        registerCallStateWatcher()
        mainHandler.postDelayed(waitForInCallMode, 300)

        return START_NOT_STICKY
    }

    @Suppress("DEPRECATION")
    private fun registerCallStateWatcher() {
        telephonyManager = getSystemService(Context.TELEPHONY_SERVICE) as? TelephonyManager
        try {
            telephonyManager?.listen(phoneStateListener, PhoneStateListener.LISTEN_CALL_STATE)
        } catch (_: SecurityException) {
            // Permission checked in Flutter prior to call
        }
    }

    private fun startRecordingAudio() {
        if (recordingStarted || finished) return
        val dir = File(filesDir, "call_recordings")
        if (!dir.exists()) dir.mkdirs()
        val file = File(dir, "call_${leadId}_${System.currentTimeMillis()}.m4a")
        outputFile = file

        // Use active AccessibilityService context when available (required for Android 10+ audio sharing)
        val recorderCtx: Context = SalesCallAccessibilityService.instance ?: this

        // VOICE_RECOGNITION is the primary source permitted for Accessibility audio sharing during calls
        val sources = intArrayOf(
            MediaRecorder.AudioSource.VOICE_RECOGNITION,
            MediaRecorder.AudioSource.VOICE_COMMUNICATION,
            MediaRecorder.AudioSource.MIC
        )

        for (src in sources) {
            try {
                val mr = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    MediaRecorder(recorderCtx)
                } else {
                    @Suppress("DEPRECATION")
                    MediaRecorder()
                }
                mr.setAudioSource(src)
                mr.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                mr.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                mr.setAudioEncodingBitRate(96000)
                mr.setAudioSamplingRate(44100)
                mr.setOutputFile(file.absolutePath)
                mr.prepare()
                mr.start()
                recorder = mr
                recordingStarted = true
                startTimeMs = System.currentTimeMillis()
                return
            } catch (_: Exception) {
                recorder = null
            }
        }
    }

    private fun stopRecordingAudio() {
        try {
            recorder?.stop()
        } catch (_: Exception) {
            // Keep partial file if non-empty
        }
        try {
            recorder?.reset()
            recorder?.release()
        } catch (_: Exception) {
        }
        recorder = null
    }

    @Suppress("DEPRECATION")
    private fun finishCallAndReturnToApp() {
        finished = true
        mainHandler.removeCallbacksAndMessages(null)
        val durationSec = ((System.currentTimeMillis() - startTimeMs) / 1000L).toInt().coerceAtLeast(1)
        stopRecordingAudio()

        try {
            telephonyManager?.listen(phoneStateListener, PhoneStateListener.LISTEN_NONE)
        } catch (_: Exception) {
        }

        val fallbackPath = outputFile?.takeIf { it.exists() && it.length() > 0 }?.absolutePath ?: ""
        val callStartWindow = startTimeMs - 15_000L

        // Wait 1.5s so OEM System Dialer finishes flushing its crystal-clear 2-way recording file,
        // then prefer the OEM 2-way file if present; otherwise fall back to our built-in Accessibility recording!
        mainHandler.postDelayed({
            val oemPath = findAndCopyLatestOemRecording(callStartWindow)
            val finalAudioPath = oemPath.ifEmpty { fallbackPath }

            val returnIntent = Intent(this, MainActivity::class.java).apply {
                action = ACTION_CALL_FINISHED
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP or
                        Intent.FLAG_ACTIVITY_REORDER_TO_FRONT
                )
                putExtra(EXTRA_LEAD_ID, leadId)
                putExtra(EXTRA_LEAD_NAME, leadName)
                putExtra(EXTRA_PHONE, phone)
                putExtra(EXTRA_AUDIO_PATH, finalAudioPath)
                putExtra(EXTRA_DURATION, durationSec)
            }
            try {
                startActivity(returnIntent)
            } catch (_: Exception) {
            }
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
        }, 1500)
    }

    private fun findAndCopyLatestOemRecording(sinceMs: Long): String {
        val extRoot = Environment.getExternalStorageDirectory() ?: return ""
        val candidateDirs = listOf(
            "Recordings/Call",
            "Recordings/Call Recordings",
            "Recordings",
            "MIUI/sound_recorder/call_rec",
            "Record/Call",
            "Record",
            "Music/Recordings/Call Recordings",
            "Music/Recordings",
            "Call",
            "Sounds/CallRecord",
            "SoundRecorder/CallRec"
        )
        val audioExts = setOf("m4a", "mp3", "amr", "aac", "wav", "ogg", "3gp", "awb", "opus")

        var newest: File? = null
        for (rel in candidateDirs) {
            val dir = File(extRoot, rel)
            if (!dir.exists() || !dir.isDirectory) continue
            try {
                val files = dir.listFiles() ?: continue
                for (f in files) {
                    if (!f.isFile || f.length() < 2048) continue
                    val ext = f.extension.lowercase()
                    if (ext !in audioExts) continue
                    if (f.lastModified() >= sinceMs) {
                        if (newest == null || f.lastModified() > newest!!.lastModified()) {
                            newest = f
                        }
                    }
                }
            } catch (_: Exception) {
            }
        }

        val found = newest ?: return ""
        return try {
            val destDir = File(filesDir, "call_recordings")
            if (!destDir.exists()) destDir.mkdirs()
            val dest = File(destDir, "oem_call_${leadId}_${System.currentTimeMillis()}.${found.extension}")
            found.copyTo(dest, overwrite = true)
            dest.absolutePath
        } catch (_: Exception) {
            found.absolutePath
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val ch = NotificationChannel(
                CHANNEL_ID,
                "Sales Call Recording",
                NotificationManager.IMPORTANCE_LOW
            )
            getSystemService(NotificationManager::class.java)?.createNotificationChannel(ch)
        }
    }

    private fun buildNotification(text: String): Notification {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setContentTitle("Sales CRM Call Recorder")
            .setContentText(text)
            .setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setOngoing(true)
            .build()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    @Suppress("DEPRECATION")
    override fun onDestroy() {
        mainHandler.removeCallbacksAndMessages(null)
        stopRecordingAudio()
        try {
            telephonyManager?.listen(phoneStateListener, PhoneStateListener.LISTEN_NONE)
        } catch (_: Exception) {
        }
        super.onDestroy()
    }
}
