package com.niresh.sales_crm_mobile

import android.content.Context
import android.os.Build
import io.github.muntashirakon.adb.AbsAdbConnectionManager
import io.github.muntashirakon.adb.AdbStream
import org.bouncycastle.asn1.x500.X500Name
import org.bouncycastle.cert.jcajce.JcaX509v3CertificateBuilder
import org.bouncycastle.operator.jcajce.JcaContentSignerBuilder
import java.io.File
import java.math.BigInteger
import java.security.KeyFactory
import java.security.KeyPairGenerator
import java.security.PrivateKey
import java.security.SecureRandom
import java.security.cert.Certificate
import java.security.cert.CertificateFactory
import java.security.spec.PKCS8EncodedKeySpec
import java.util.Date

/**
 * Standalone 1-APK Wireless ADB Manager (libadb-android).
 * Enables pairing once via Android 11+ Wireless Debugging (no PC, no Shizuku app, no Root)
 * and launching our uid=2000 VoiceCallShellRecorder via app_process for true 2-way VOICE_CALL audio!
 */
class LocalAdbManager private constructor(private val appContext: Context) : AbsAdbConnectionManager() {

    private val privKey: PrivateKey
    private val cert: Certificate

    @Volatile
    private var activeShellStream: AdbStream? = null

    init {
        api = Build.VERSION.SDK_INT
        val pair = loadOrCreateKeyAndCert(appContext)
        privKey = pair.first
        cert = pair.second
    }

    override fun getPrivateKey(): PrivateKey = privKey

    override fun getCertificate(): Certificate = cert

    override fun getDeviceName(): String = "SalesCRMCallRecorder"

    private fun loadOrCreateKeyAndCert(ctx: Context): Pair<PrivateKey, Certificate> {
        val dir = File(ctx.filesDir, "adb_keys")
        if (!dir.exists()) dir.mkdirs()
        val keyFile = File(dir, "adb_priv.pk8")
        val certFile = File(dir, "adb_cert.der")

        if (keyFile.exists() && certFile.exists()) {
            try {
                val kf = KeyFactory.getInstance("RSA")
                val loadedKey = kf.generatePrivate(PKCS8EncodedKeySpec(keyFile.readBytes()))
                val cf = CertificateFactory.getInstance("X.509")
                val loadedCert = certFile.inputStream().use { cf.generateCertificate(it) }
                return Pair(loadedKey, loadedCert)
            } catch (_: Exception) {
            }
        }

        val kpg = KeyPairGenerator.getInstance("RSA")
        kpg.initialize(2048, SecureRandom())
        val kp = kpg.generateKeyPair()

        val now = System.currentTimeMillis()
        val notBefore = Date(now - 86_400_000L)
        val notAfter = Date(now + 10L * 365L * 86_400_000L)
        val subject = X500Name("CN=SalesCRMCallRecorder")
        val serial = BigInteger(64, SecureRandom()).abs()

        val builder = JcaX509v3CertificateBuilder(
            subject,
            serial,
            notBefore,
            notAfter,
            subject,
            kp.public
        )
        val signer = JcaContentSignerBuilder("SHA256WithRSAEncryption").build(kp.private)
        val holder = builder.build(signer)
        val cf = CertificateFactory.getInstance("X.509")
        val generatedCert = holder.encoded.inputStream().use { cf.generateCertificate(it) }

        keyFile.writeBytes(kp.private.encoded)
        certFile.writeBytes(generatedCert.encoded)
        return Pair(kp.private, generatedCert)
    }

    fun isPaired(): Boolean {
        val prefs = appContext.getSharedPreferences("sales_crm_adb", Context.MODE_PRIVATE)
        return prefs.getBoolean("paired", false)
    }

    fun pairAndConnect(pairingPort: Int, pairingCode: String): Pair<Boolean, String> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            return Pair(false, "Wireless ADB pairing requires Android 11 or higher.")
        }
        return try {
            val paired = pair("127.0.0.1", pairingPort, pairingCode.trim())
            if (!paired) {
                return Pair(false, "Pairing rejected. Check the 5-digit port & 6-digit code.")
            }
            appContext.getSharedPreferences("sales_crm_adb", Context.MODE_PRIVATE)
                .edit()
                .putBoolean("paired", true)
                .apply()

            val connected = tryAutoConnect()
            if (connected) {
                Pair(true, "Paired & Connected! HD 2-Way VOICE_CALL recording is now active.")
            } else {
                Pair(true, "Paired! Keep Wireless Debugging ON when calling to auto-connect.")
            }
        } catch (e: Exception) {
            Pair(false, "Pairing failed: ${e.message ?: e.javaClass.simpleName}")
        }
    }

    fun tryAutoConnect(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return false
        return try {
            if (isConnected) return true
            autoConnect(appContext, 4000)
        } catch (_: Exception) {
            false
        }
    }

    /**
     * Launches VoiceCallShellRecorder as uid=2000 (shell) via app_process, which holds
     * CAPTURE_AUDIO_OUTPUT and can record true 2-way AudioSource.VOICE_CALL on Android 11-15!
     */
    fun startPrivilegedVoiceCallRecording(tmpWavPath: String, stopFlagPath: String): Boolean {
        return try {
            if (!tryAutoConnect()) return false
            val apkPath = appContext.applicationInfo.sourceDir
            val cmd = "rm -f '$tmpWavPath' '$stopFlagPath'; " +
                "CLASSPATH='$apkPath' app_process /system/bin " +
                "com.niresh.sales_crm_mobile.VoiceCallShellRecorder '$tmpWavPath' '$stopFlagPath'"
            activeShellStream = openStream("shell:$cmd")
            true
        } catch (_: Exception) {
            activeShellStream = null
            false
        }
    }

    fun stopPrivilegedVoiceCallRecording(tmpWavPath: String, stopFlagPath: String, destFile: File): String {
        return try {
            if (tryAutoConnect()) {
                // Signal VoiceCallShellRecorder to stop & flush WAV header
                try {
                    val stopStream = openStream("shell:touch '$stopFlagPath'")
                    stopStream.close()
                } catch (_: Exception) {
                }

                // Wait up to 2.5s for app_process to finish patching the WAV header & chmod 644
                Thread.sleep(900)

                // Copy /data/local/tmp/*.wav directly over ADB stream into our app's private destFile
                val catStream = openStream("shell:cat '$tmpWavPath'")
                catStream.openInputStream().use { input ->
                    destFile.outputStream().use { output ->
                        input.copyTo(output)
                    }
                }
                catStream.close()

                // Cleanup temp files
                try {
                    val rmStream = openStream("shell:rm -f '$tmpWavPath' '$stopFlagPath'")
                    rmStream.close()
                } catch (_: Exception) {
                }
            }
            try {
                activeShellStream?.close()
            } catch (_: Exception) {
            }
            activeShellStream = null

            if (destFile.exists() && destFile.length() > 1024) destFile.absolutePath else ""
        } catch (_: Exception) {
            try {
                activeShellStream?.close()
            } catch (_: Exception) {
            }
            activeShellStream = null
            ""
        }
    }

    companion object {
        @Volatile
        private var INSTANCE: LocalAdbManager? = null

        fun getInstance(context: Context): LocalAdbManager {
            return INSTANCE ?: synchronized(this) {
                INSTANCE ?: LocalAdbManager(context.applicationContext).also { INSTANCE = it }
            }
        }
    }
}
