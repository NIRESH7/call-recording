package com.niresh.sales_crm_mobile

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioDeviceInfo
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.MediaRecorder
import android.media.audiofx.AcousticEchoCanceler
import android.media.audiofx.NoiseSuppressor
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.MediaStore
import android.telephony.PhoneStateListener
import android.telephony.TelephonyManager
import java.io.File
import java.io.FileOutputStream
import java.io.RandomAccessFile
import kotlin.concurrent.thread
import kotlin.math.roundToInt

class CallRecordingService : Service() {
    companion object {
        const val CHANNEL_ID = "sales_crm_call_recording"
        const val NOTIF_ID = 4001
        const val EXTRA_LEAD_ID = "leadId"
        const val EXTRA_LEAD_NAME = "leadName"
        const val EXTRA_PHONE = "phone"
        const val EXTRA_AUDIO_MODE = "audioMode"
        const val EXTRA_AUDIO_PATH = "audioPath"
        const val EXTRA_DURATION = "durationSeconds"
        const val ACTION_CALL_FINISHED = "com.niresh.sales_crm_mobile.CALL_FINISHED"

        // Audio modes:
        // "raw_boost"  -> Cube ACR style: AudioRecord + UNPROCESSED/CAMCORDER + AEC OFF + 3.5x Gain Boost (.wav)
        // "voice_rec"  -> MediaRecorder VOICE_RECOGNITION (.m4a) — proven on Vivo/iQOO/Android Go
        // "camcorder"  -> MediaRecorder CAMCORDER (.m4a) — skips voice-call AEC on many Redmi/Samsung devices
        // "mic"        -> MediaRecorder MIC (.m4a)
        const val MODE_RAW_BOOST = "raw_boost"
        const val MODE_VOICE_REC = "voice_rec"
        const val MODE_CAMCORDER = "camcorder"
        const val MODE_MIC = "mic"

        @Volatile
        var isCallActive: Boolean = false
    }

    private var recorder: MediaRecorder? = null
    private var audioRecord: AudioRecord? = null
    private var aecEffect: AcousticEchoCanceler? = null
    private var nsEffect: NoiseSuppressor? = null
    @Volatile private var pcmRecordingActive: Boolean = false
    private var pcmThread: Thread? = null

    private var outputFile: File? = null
    private var adbTmpWavPath: String = ""
    private var adbStopFlagPath: String = ""
    @Volatile private var adbRecorderStarted: Boolean = false
    private var leadId: Int = 0
    private var leadName: String = ""
    private var phone: String = ""
    private var audioMode: String = MODE_RAW_BOOST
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
                enableSpeakerphoneForCall(audio)
                mainHandler.postDelayed({ if (!finished) enableSpeakerphoneForCall(audio) }, 700)
                mainHandler.postDelayed({ if (!finished) enableSpeakerphoneForCall(audio) }, 1600)

                mainHandler.postDelayed({
                    if (!finished && !recordingStarted) {
                        startRecordingAudio()
                    }
                }, 400)

                // Poll for the system dialer's built-in "Record" button every 1.2s for 18s
                // (catches the exact second the client picks up and the Record button enables!)
                scheduleAutoRecordChecks(15)
            } else {
                mainHandler.postDelayed(this, 300)
            }
        }
    }

    private fun scheduleAutoRecordChecks(remainingAttempts: Int) {
        if (finished || remainingAttempts <= 0 || SalesCallAccessibilityService.autoRecordTappedForCall) return
        mainHandler.postDelayed({
            if (finished) return@postDelayed
            val tapped = SalesCallAccessibilityService.instance?.tryAutoTapDialerRecord() == true
            if (!tapped) {
                scheduleAutoRecordChecks(remainingAttempts - 1)
            } else {
                // One extra check 1s later to auto-accept any "Start recording?" confirmation popup
                mainHandler.postDelayed({
                    if (!finished) SalesCallAccessibilityService.instance?.tryAutoTapDialerRecord()
                }, 1000)
            }
        }, 1200)
    }

    @Suppress("DEPRECATION")
    private fun enableSpeakerphoneForCall(audio: AudioManager?) {
        if (audio == null) return
        try {
            if (audio.isWiredHeadsetOn || audio.isBluetoothScoOn || audio.isBluetoothA2dpOn) return
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val speaker = audio.availableCommunicationDevices.firstOrNull {
                    it.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER
                }
                if (speaker != null) {
                    audio.setCommunicationDevice(speaker)
                }
            }
            audio.isSpeakerphoneOn = true
            val maxVol = audio.getStreamMaxVolume(AudioManager.STREAM_VOICE_CALL)
            val curVol = audio.getStreamVolume(AudioManager.STREAM_VOICE_CALL)
            val targetVol = (maxVol * 0.85).toInt().coerceAtLeast(1)
            if (curVol < targetVol) {
                audio.setStreamVolume(AudioManager.STREAM_VOICE_CALL, targetVol, 0)
            }
        } catch (_: Exception) {
        }
    }

    @Suppress("DEPRECATION")
    private fun restoreSpeakerphone() {
        try {
            val audio = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                audio.clearCommunicationDevice()
            }
            audio.isSpeakerphoneOn = false
        } catch (_: Exception) {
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
        audioMode = intent?.getStringExtra(EXTRA_AUDIO_MODE) ?: MODE_RAW_BOOST
        sawOffHook = false
        recordingStarted = false
        finished = false
        adbRecorderStarted = false
        adbTmpWavPath = ""
        adbStopFlagPath = ""
        startTimeMs = System.currentTimeMillis()
        isCallActive = true
        SalesCallAccessibilityService.resetForNewCall()

        createNotificationChannel()
        val notif = buildNotification("Calling $leadName ($phone)...")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTIF_ID, notif, ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE)
        } else {
            startForeground(NOTIF_ID, notif)
        }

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
        }
    }

    private fun startRecordingAudio() {
        if (recordingStarted || finished) return
        val dir = File(filesDir, "call_recordings")
        if (!dir.exists()) dir.mkdirs()

        // Priority 1: Standalone Wireless ADB uid=2000 VOICE_CALL recorder (true 2-way audio on ALL Android 11-15!)
        val adbMgr = LocalAdbManager.getInstance(this)
        if (adbMgr.isPaired()) {
            val ts = System.currentTimeMillis()
            val tmpWav = "/data/local/tmp/sales_crm_${leadId}_$ts.wav"
            val stopFlag = "/data/local/tmp/sales_crm_${leadId}_$ts.stop"
            adbTmpWavPath = tmpWav
            adbStopFlagPath = stopFlag
            thread(start = true, name = "SalesCrmAdbStart") {
                if (adbMgr.startPrivilegedVoiceCallRecording(tmpWav, stopFlag)) {
                    adbRecorderStarted = true
                }
            }
        }

        // Cube ACR style low-level AudioRecord + Echo Canceler OFF + 3.5x Gain Boost (backup)
        if (audioMode == MODE_RAW_BOOST) {
            val wavFile = File(dir, "boost_call_${leadId}_${System.currentTimeMillis()}.wav")
            if (startBoostedAudioRecord(wavFile)) {
                outputFile = wavFile
                recordingStarted = true
                startTimeMs = System.currentTimeMillis()
                return
            }
        }

        // MediaRecorder modes (or fallback if AudioRecord init failed)
        val m4aFile = File(dir, "call_${leadId}_${System.currentTimeMillis()}.m4a")
        outputFile = m4aFile

        val recorderCtx: Context = SalesCallAccessibilityService.instance ?: this
        val sources = when (audioMode) {
            MODE_CAMCORDER -> intArrayOf(
                MediaRecorder.AudioSource.CAMCORDER,
                MediaRecorder.AudioSource.VOICE_RECOGNITION,
                MediaRecorder.AudioSource.MIC
            )
            MODE_MIC -> intArrayOf(
                MediaRecorder.AudioSource.MIC,
                MediaRecorder.AudioSource.VOICE_RECOGNITION,
                MediaRecorder.AudioSource.CAMCORDER
            )
            else -> intArrayOf(
                MediaRecorder.AudioSource.VOICE_RECOGNITION,
                MediaRecorder.AudioSource.CAMCORDER,
                MediaRecorder.AudioSource.VOICE_COMMUNICATION,
                MediaRecorder.AudioSource.MIC
            )
        }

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
                mr.setOutputFile(m4aFile.absolutePath)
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

    /**
     * Cube ACR style low-level AudioRecord engine:
     * 1) Uses UNPROCESSED / CAMCORDER / VOICE_RECOGNITION via Accessibility context
     * 2) Explicitly disables AcousticEchoCanceler & NoiseSuppressor so speaker voice isn't erased
     * 3) Applies 3.5x soft-clipped PCM gain boost to amplify quiet far-end audio
     */
    private fun startBoostedAudioRecord(targetWav: File): Boolean {
        val sampleRate = 16000
        val channelConfig = AudioFormat.CHANNEL_IN_MONO
        val audioFormat = AudioFormat.ENCODING_PCM_16BIT
        val minBuf = AudioRecord.getMinBufferSize(sampleRate, channelConfig, audioFormat)
        if (minBuf <= 0) return false
        val bufferSize = (minBuf * 4).coerceAtLeast(8192)

        val recorderCtx: Context = SalesCallAccessibilityService.instance ?: this
        // Android 10-15 ONLY allows VOICE_RECOGNITION (with Accessibility context) to receive
        // non-silent audio during MODE_IN_CALL! Putting VOICE_RECOGNITION first prevents silent files.
        val candidateSources = mutableListOf(
            MediaRecorder.AudioSource.VOICE_RECOGNITION,
            MediaRecorder.AudioSource.VOICE_COMMUNICATION,
            MediaRecorder.AudioSource.MIC,
            MediaRecorder.AudioSource.CAMCORDER
        )

        var chosenRecord: AudioRecord? = null
        for (src in candidateSources) {
            try {
                val ar = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    AudioRecord.Builder()
                        .setContext(recorderCtx)
                        .setAudioSource(src)
                        .setAudioFormat(
                            AudioFormat.Builder()
                                .setEncoding(audioFormat)
                                .setSampleRate(sampleRate)
                                .setChannelMask(channelConfig)
                                .build()
                        )
                        .setBufferSizeInBytes(bufferSize)
                        .build()
                } else {
                    AudioRecord(src, sampleRate, channelConfig, audioFormat, bufferSize)
                }
                if (ar.state == AudioRecord.STATE_INITIALIZED) {
                    chosenRecord = ar
                    break
                } else {
                    ar.release()
                }
            } catch (_: Exception) {
            }
        }

        val ar = chosenRecord ?: return false
        audioRecord = ar

        // Explicitly disable Acoustic Echo Cancellation & Noise Suppression when available
        try {
            if (AcousticEchoCanceler.isAvailable()) {
                aecEffect = AcousticEchoCanceler.create(ar.audioSessionId)?.apply { enabled = false }
            }
        } catch (_: Exception) {
        }
        try {
            if (NoiseSuppressor.isAvailable()) {
                nsEffect = NoiseSuppressor.create(ar.audioSessionId)?.apply { enabled = false }
            }
        } catch (_: Exception) {
        }

        return try {
            ar.startRecording()
            pcmRecordingActive = true
            pcmThread = thread(start = true, name = "SalesCrmBoostRecorder") {
                writeBoostedWav(ar, targetWav, sampleRate, bufferSize)
            }
            true
        } catch (_: Exception) {
            stopBoostedAudioRecord()
            false
        }
    }

    private fun writeBoostedWav(ar: AudioRecord, wavFile: File, sampleRate: Int, bufferSize: Int) {
        val shortBuf = ShortArray(bufferSize / 2)
        val byteBuf = ByteArray(bufferSize)
        var totalDataBytes = 0L
        val gain = 3.5f

        try {
            FileOutputStream(wavFile).use { fos ->
                // Write placeholder 44-byte WAV header
                fos.write(ByteArray(44))

                while (pcmRecordingActive) {
                    val read = ar.read(shortBuf, 0, shortBuf.size)
                    if (read > 0) {
                        var bi = 0
                        for (i in 0 until read) {
                            // Soft-clipped gain boost: amplifies quiet far-end audio cleanly
                            val scaled = shortBuf[i] * gain
                            val clamped = when {
                                scaled > 32000f -> 32000
                                scaled < -32000f -> -32000
                                else -> scaled.roundToInt()
                            }
                            byteBuf[bi++] = (clamped and 0xFF).toByte()
                            byteBuf[bi++] = ((clamped shr 8) and 0xFF).toByte()
                        }
                        fos.write(byteBuf, 0, bi)
                        totalDataBytes += bi
                    }
                }
            }

            // Patch WAV header with final PCM size
            if (wavFile.exists() && totalDataBytes > 0) {
                patchWavHeader(wavFile, totalDataBytes, sampleRate, 1, 16)
            }
        } catch (_: Exception) {
        }
    }

    private fun patchWavHeader(
        file: File,
        pcmDataSize: Long,
        sampleRate: Int,
        channels: Int,
        bitsPerSample: Int
    ) {
        val totalChunkSize = pcmDataSize + 36
        val byteRate = sampleRate * channels * bitsPerSample / 8
        val blockAlign = channels * bitsPerSample / 8
        val header = ByteArray(44)

        header[0] = 'R'.code.toByte(); header[1] = 'I'.code.toByte(); header[2] = 'F'.code.toByte(); header[3] = 'F'.code.toByte()
        writeIntLE(header, 4, totalChunkSize.toInt())
        header[8] = 'W'.code.toByte(); header[9] = 'A'.code.toByte(); header[10] = 'V'.code.toByte(); header[11] = 'E'.code.toByte()
        header[12] = 'f'.code.toByte(); header[13] = 'm'.code.toByte(); header[14] = 't'.code.toByte(); header[15] = ' '.code.toByte()
        writeIntLE(header, 16, 16)
        writeShortLE(header, 20, 1) // PCM
        writeShortLE(header, 22, channels)
        writeIntLE(header, 24, sampleRate)
        writeIntLE(header, 28, byteRate)
        writeShortLE(header, 32, blockAlign)
        writeShortLE(header, 34, bitsPerSample)
        header[36] = 'd'.code.toByte(); header[37] = 'a'.code.toByte(); header[38] = 't'.code.toByte(); header[39] = 'a'.code.toByte()
        writeIntLE(header, 40, pcmDataSize.toInt())

        RandomAccessFile(file, "rw").use { raf ->
            raf.seek(0)
            raf.write(header)
        }
    }

    private fun writeIntLE(buf: ByteArray, offset: Int, value: Int) {
        buf[offset] = (value and 0xFF).toByte()
        buf[offset + 1] = ((value shr 8) and 0xFF).toByte()
        buf[offset + 2] = ((value shr 16) and 0xFF).toByte()
        buf[offset + 3] = ((value shr 24) and 0xFF).toByte()
    }

    private fun writeShortLE(buf: ByteArray, offset: Int, value: Int) {
        buf[offset] = (value and 0xFF).toByte()
        buf[offset + 1] = ((value shr 8) and 0xFF).toByte()
    }

    private fun stopBoostedAudioRecord() {
        pcmRecordingActive = false
        try {
            audioRecord?.stop()
        } catch (_: Exception) {
        }
        try {
            pcmThread?.join(600)
        } catch (_: Exception) {
        }
        pcmThread = null
        try {
            aecEffect?.release()
        } catch (_: Exception) {
        }
        aecEffect = null
        try {
            nsEffect?.release()
        } catch (_: Exception) {
        }
        nsEffect = null
        try {
            audioRecord?.release()
        } catch (_: Exception) {
        }
        audioRecord = null
    }

    private fun stopRecordingAudio() {
        stopBoostedAudioRecord()
        try {
            recorder?.stop()
        } catch (_: Exception) {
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
        isCallActive = false
        mainHandler.removeCallbacksAndMessages(null)
        val durationSec = ((System.currentTimeMillis() - startTimeMs) / 1000L).toInt().coerceAtLeast(1)
        stopRecordingAudio()
        restoreSpeakerphone()

        try {
            telephonyManager?.listen(phoneStateListener, PhoneStateListener.LISTEN_NONE)
        } catch (_: Exception) {
        }

        val fallbackPath = outputFile?.takeIf { it.exists() && it.length() > 44 }?.absolutePath ?: ""
        val callStartWindow = startTimeMs - 30_000L

        // If Priority-1 Wireless ADB VOICE_CALL recorder ran, pull its crystal-clear 2-way WAV first!
        if (adbRecorderStarted && adbTmpWavPath.isNotEmpty()) {
            val tmpWav = adbTmpWavPath
            val stopFlag = adbStopFlagPath
            thread(start = true, name = "SalesCrmAdbStop") {
                val destDir = File(filesDir, "call_recordings")
                if (!destDir.exists()) destDir.mkdirs()
                val destFile = File(destDir, "hd_voice_call_${leadId}_${System.currentTimeMillis()}.wav")
                val adbPath = LocalAdbManager.getInstance(this)
                    .stopPrivilegedVoiceCallRecording(tmpWav, stopFlag, destFile)
                mainHandler.post {
                    if (adbPath.isNotEmpty()) {
                        deliverCallResultAndStop(adbPath, durationSec)
                    } else {
                        pollForOemRecordingAndReturn(callStartWindow, fallbackPath, durationSec, 8)
                    }
                }
            }
            return
        }

        // Priority 2: Poll every 800ms for up to 6.4s so MIUI/Samsung/Vivo/ODialer finish flushing 2-way audio
        pollForOemRecordingAndReturn(
            callStartWindow = callStartWindow,
            fallbackPath = fallbackPath,
            durationSec = durationSec,
            attemptsLeft = 8
        )
    }

    private fun deliverCallResultAndStop(finalAudioPath: String, durationSec: Int) {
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
    }

    private fun pollForOemRecordingAndReturn(
        callStartWindow: Long,
        fallbackPath: String,
        durationSec: Int,
        attemptsLeft: Int
    ) {
        val delayMs = if (attemptsLeft == 8) 1600L else 800L
        mainHandler.postDelayed({
            val oemPath = findAndCopyLatestOemRecording(callStartWindow)
                .ifEmpty { findViaMediaStore(callStartWindow) }

            if (oemPath.isNotEmpty() || attemptsLeft <= 1) {
                deliverCallResultAndStop(oemPath.ifEmpty { fallbackPath }, durationSec)
            } else {
                pollForOemRecordingAndReturn(callStartWindow, fallbackPath, durationSec, attemptsLeft - 1)
            }
        }, delayMs)
    }

    private fun findViaMediaStore(sinceMs: Long): String {
        val sinceSec = sinceMs / 1000L
        val projection = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.DISPLAY_NAME,
            MediaStore.Audio.Media.SIZE,
            MediaStore.Audio.Media.DATE_MODIFIED
        )
        val selection = "${MediaStore.Audio.Media.DATE_MODIFIED} >= ? AND ${MediaStore.Audio.Media.SIZE} >= ?"
        val selectionArgs = arrayOf(sinceSec.toString(), "2048")
        val sortOrder = "${MediaStore.Audio.Media.DATE_MODIFIED} DESC"

        try {
            contentResolver.query(
                MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                projection,
                selection,
                selectionArgs,
                sortOrder
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val id = cursor.getLong(cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID))
                    val name = cursor.getString(cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DISPLAY_NAME)) ?: "oem_call.m4a"
                    val ext = name.substringAfterLast('.', "m4a").lowercase()
                    val uri = ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, id)

                    val destDir = File(filesDir, "call_recordings")
                    if (!destDir.exists()) destDir.mkdirs()
                    val dest = File(destDir, "oem_call_${leadId}_${System.currentTimeMillis()}.$ext")
                    contentResolver.openInputStream(uri)?.use { input ->
                        dest.outputStream().use { output -> input.copyTo(output) }
                    }
                    if (dest.exists() && dest.length() >= 2048) {
                        return dest.absolutePath
                    }
                }
            }
        } catch (_: Exception) {
        }
        return ""
    }

    private fun findAndCopyLatestOemRecording(sinceMs: Long): String {
        val extRoot = Environment.getExternalStorageDirectory() ?: return ""
        val candidateRoots = listOf(
            "MIUI/sound_recorder/call_rec",
            "MIUI/sound_recorder",
            "Recordings/Call",
            "Recordings/Call Recordings",
            "Recordings",
            "Music/Recordings/Call Recordings",
            "Music/Recordings",
            "Record/Call",
            "Record",
            "Call",
            "Sounds/CallRecord",
            "Sounds",
            "SoundRecorder"
        )
        val audioExts = setOf("m4a", "mp3", "amr", "aac", "wav", "ogg", "3gp", "awb", "opus")

        var newest: File? = null
        for (rel in candidateRoots) {
            val root = File(extRoot, rel)
            if (!root.exists() || !root.isDirectory) continue
            try {
                root.walkTopDown().maxDepth(4).forEach { f ->
                    if (f.isFile && f.length() >= 2048 && f.extension.lowercase() in audioExts) {
                        if (f.lastModified() >= sinceMs) {
                            if (newest == null || f.lastModified() > newest!!.lastModified()) {
                                newest = f
                            }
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
        isCallActive = false
        mainHandler.removeCallbacksAndMessages(null)
        stopRecordingAudio()
        restoreSpeakerphone()
        try {
            telephonyManager?.listen(phoneStateListener, PhoneStateListener.LISTEN_NONE)
        } catch (_: Exception) {
        }
        super.onDestroy()
    }
}
