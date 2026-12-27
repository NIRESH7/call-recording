package com.niresh.sales_crm_mobile

import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import java.io.File
import java.io.FileOutputStream
import java.io.RandomAccessFile

/**
 * Executed out-of-process as uid=2000 (shell) via:
 *   CLASSPATH=<apk> app_process /system/bin com.niresh.sales_crm_mobile.VoiceCallShellRecorder <out.wav> <stop.flag>
 *
 * Because uid=2000 holds CAPTURE_AUDIO_OUTPUT, AudioSource.VOICE_CALL captures BOTH
 * uplink (Sales) + downlink (Client) cleanly on non-rooted Android 11-15 devices!
 */
object VoiceCallShellRecorder {
    @JvmStatic
    fun main(args: Array<String>) {
        if (args.size < 2) return
        val outFile = File(args[0])
        val stopFlag = File(args[1])

        val sampleRate = 16000
        val channelConfig = AudioFormat.CHANNEL_IN_MONO
        val audioFormat = AudioFormat.ENCODING_PCM_16BIT
        val minBuf = AudioRecord.getMinBufferSize(sampleRate, channelConfig, audioFormat)
        if (minBuf <= 0) return
        val bufferSize = (minBuf * 4).coerceAtLeast(8192)

        val sources = intArrayOf(
            MediaRecorder.AudioSource.VOICE_CALL,
            MediaRecorder.AudioSource.VOICE_COMMUNICATION,
            MediaRecorder.AudioSource.VOICE_RECOGNITION,
            MediaRecorder.AudioSource.MIC
        )

        var ar: AudioRecord? = null
        for (src in sources) {
            try {
                val candidate = AudioRecord(src, sampleRate, channelConfig, audioFormat, bufferSize)
                if (candidate.state == AudioRecord.STATE_INITIALIZED) {
                    candidate.startRecording()
                    if (candidate.recordingState == AudioRecord.RECORDSTATE_RECORDING) {
                        ar = candidate
                        break
                    }
                }
                candidate.release()
            } catch (_: Exception) {
            }
        }

        val recorder = ar ?: return
        val buf = ByteArray(bufferSize)
        var totalBytes = 0L
        val maxDurationMs = 60L * 60L * 1000L // 1 hour safety cap
        val startMs = System.currentTimeMillis()

        try {
            FileOutputStream(outFile).use { fos ->
                fos.write(ByteArray(44)) // Placeholder WAV header
                while (!stopFlag.exists() && (System.currentTimeMillis() - startMs) < maxDurationMs) {
                    val read = recorder.read(buf, 0, buf.size)
                    if (read > 0) {
                        fos.write(buf, 0, read)
                        totalBytes += read
                    }
                }
            }
            if (outFile.exists() && totalBytes > 0) {
                patchWavHeader(outFile, totalBytes, sampleRate, 1, 16)
                outFile.setReadable(true, false)
            }
        } catch (_: Exception) {
        } finally {
            try {
                recorder.stop()
            } catch (_: Exception) {
            }
            try {
                recorder.release()
            } catch (_: Exception) {
            }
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
        writeShortLE(header, 20, 1)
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
}
