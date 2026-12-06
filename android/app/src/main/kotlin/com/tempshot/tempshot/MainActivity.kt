package com.tempshot.tempshot

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageInstaller
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.security.MessageDigest
import java.util.concurrent.atomic.AtomicBoolean

class MainActivity : FlutterActivity() {
    companion object {
        private const val UPDATE_CHANNEL = "com.tempshot.tempshot/app_update"
        private const val ACTION_INSTALL_RESULT = "com.tempshot.tempshot.ACTION_INSTALL_RESULT"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getAppInfo" -> result.success(readAppInfo())
                    "canRequestPackageInstalls" -> {
                        val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            packageManager.canRequestPackageInstalls()
                        } else {
                            true
                        }
                        result.success(allowed)
                    }
                    "openInstallPermissionSettings" -> {
                        openInstallSettings()
                        result.success(true)
                    }
                    "getInstalledSignatureSha256" -> {
                        result.success(getInstalledSigningSha256())
                    }
                    "installApk", "installApkWithPackageInstaller" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Missing APK path", null)
                        } else {
                            installWithPackageInstaller(path, result)
                        }
                    }
                    "saveApkToDownloads" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.success(null)
                        } else {
                            result.success(saveApkToDownloads(path))
                        }
                    }
                    "uninstallCurrentApp" -> {
                        uninstallCurrentApp()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun readAppInfo(): Map<String, Any?> {
        val pkgInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.getPackageInfo(packageName, PackageManager.PackageInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            packageManager.getPackageInfo(packageName, 0)
        }
        val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            pkgInfo.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            pkgInfo.versionCode.toLong()
        }
        return mapOf(
            "versionName" to (pkgInfo.versionName ?: "1.0.1"),
            "versionCode" to versionCode.toInt(),
            "supportedAbis" to Build.SUPPORTED_ABIS.toList(),
            "signingSha256" to getInstalledSigningSha256(),
        )
    }

    private fun openInstallSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val intent = Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:$packageName")
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
        }
    }

    private fun isInsideAppStorage(file: File): Boolean {
        return try {
            val canonical = file.canonicalPath
            val cachePath = cacheDir.canonicalPath
            val filesPath = filesDir.canonicalPath
            canonical.startsWith(cachePath) || canonical.startsWith(filesPath)
        } catch (_: Exception) {
            false
        }
    }

    private fun sha256Hex(bytes: ByteArray): String {
        val digest = MessageDigest.getInstance("SHA-256").digest(bytes)
        return digest.joinToString("") { "%02X".format(it) }
    }

    private fun getInstalledSigningSha256(): String? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                val info = packageManager.getPackageInfo(
                    packageName,
                    PackageManager.GET_SIGNING_CERTIFICATES
                )
                val signers = info.signingInfo?.apkContentsSigners
                if (!signers.isNullOrEmpty()) sha256Hex(signers[0].toByteArray()) else null
            } else {
                @Suppress("DEPRECATION")
                val info = packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNATURES)
                @Suppress("DEPRECATION")
                val sigs = info.signatures
                if (!sigs.isNullOrEmpty()) sha256Hex(sigs[0].toByteArray()) else null
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun getApkSigningSha256(apkFile: File): String? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                val flags = PackageManager.GET_SIGNING_CERTIFICATES
                val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    packageManager.getPackageArchiveInfo(
                        apkFile.absolutePath,
                        PackageManager.PackageInfoFlags.of(flags.toLong())
                    )
                } else {
                    @Suppress("DEPRECATION")
                    packageManager.getPackageArchiveInfo(apkFile.absolutePath, flags)
                }
                val signers = info?.signingInfo?.apkContentsSigners
                if (!signers.isNullOrEmpty()) sha256Hex(signers[0].toByteArray()) else null
            } else {
                @Suppress("DEPRECATION")
                val info = packageManager.getPackageArchiveInfo(
                    apkFile.absolutePath,
                    PackageManager.GET_SIGNATURES
                )
                @Suppress("DEPRECATION")
                val sigs = info?.signatures
                if (!sigs.isNullOrEmpty()) sha256Hex(sigs[0].toByteArray()) else null
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun installWithPackageInstaller(apkPath: String, result: MethodChannel.Result) {
        val file = File(apkPath)
        if (!file.exists() || !isInsideAppStorage(file)) {
            result.success("STORAGE")
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            !packageManager.canRequestPackageInstalls()
        ) {
            openInstallSettings()
            result.success("NEEDS_PERMISSION")
            return
        }

        val installedSig = getInstalledSigningSha256()
        val apkSig = getApkSigningSha256(file)
        if (apkSig == null) {
            result.success("FAILURE:Unsigned or corrupt APK")
            return
        }
        if (installedSig != null && installedSig != apkSig) {
            result.success("CONFLICT")
            return
        }

        val packageInstaller = packageManager.packageInstaller
        val params = PackageInstaller.SessionParams(
            PackageInstaller.SessionParams.MODE_FULL_INSTALL
        ).apply {
            setSize(file.length())
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
            }
        }

        val replied = AtomicBoolean(false)
        var session: PackageInstaller.Session? = null
        try {
            val sessionId = packageInstaller.createSession(params)
            session = packageInstaller.openSession(sessionId)

            session.openWrite("tempshot_update.apk", 0, file.length()).use { out ->
                FileInputStream(file).use { input ->
                    input.copyTo(out)
                }
                session.fsync(out)
            }

            val action = "$ACTION_INSTALL_RESULT.$sessionId"
            val receiver = object : BroadcastReceiver() {
                override fun onReceive(ctx: Context?, intent: Intent?) {
                    if (intent == null) return
                    val status = intent.getIntExtra(
                        PackageInstaller.EXTRA_STATUS,
                        PackageInstaller.STATUS_FAILURE
                    )
                    if (status == PackageInstaller.STATUS_PENDING_USER_ACTION) {
                        val confirmIntent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            intent.getParcelableExtra(Intent.EXTRA_INTENT, Intent::class.java)
                        } else {
                            @Suppress("DEPRECATION")
                            intent.getParcelableExtra(Intent.EXTRA_INTENT)
                        }
                        if (confirmIntent != null) {
                            confirmIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(confirmIntent)
                        }
                        return
                    }

                    try {
                        unregisterReceiver(this)
                    } catch (_: Exception) {}

                    if (replied.compareAndSet(false, true)) {
                        val msg = intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE) ?: ""
                        when (status) {
                            PackageInstaller.STATUS_SUCCESS -> result.success("SUCCESS")
                            PackageInstaller.STATUS_FAILURE_CONFLICT -> result.success("CONFLICT")
                            PackageInstaller.STATUS_FAILURE_STORAGE -> result.success("STORAGE")
                            PackageInstaller.STATUS_FAILURE_ABORTED -> result.success("ABORTED")
                            else -> result.success("FAILURE:$msg")
                        }
                    }
                }
            }

            ContextCompat.registerReceiver(
                this,
                receiver,
                IntentFilter(action),
                ContextCompat.RECEIVER_NOT_EXPORTED
            )

            val callbackIntent = Intent(action).setPackage(packageName)
            val pendingFlags = PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0
            val pendingIntent = PendingIntent.getBroadcast(
                this,
                sessionId,
                callbackIntent,
                pendingFlags
            )
            session.commit(pendingIntent.intentSender)
            session.close()
        } catch (e: Exception) {
            try {
                session?.abandon()
            } catch (_: Exception) {}
            if (replied.compareAndSet(false, true)) {
                // Fallback to FileProvider VIEW intent if PackageInstaller session fails on OEM ROMs
                try {
                    val apkUri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
                    val fallbackIntent = Intent(Intent.ACTION_VIEW).apply {
                        setDataAndType(apkUri, "application/vnd.android.package-archive")
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(fallbackIntent)
                    result.success("SUCCESS")
                } catch (_: Exception) {
                    result.success("FAILURE:${e.message ?: "unknown"}")
                }
            }
        }
    }

    private fun saveApkToDownloads(apkPath: String): String? {
        val file = File(apkPath)
        if (!file.exists() || !isInsideAppStorage(file)) return null
        return try {
            val fileName = file.name
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val values = ContentValues().apply {
                    put(MediaStore.Downloads.DISPLAY_NAME, fileName)
                    put(MediaStore.Downloads.MIME_TYPE, "application/vnd.android.package-archive")
                    put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
                }
                val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                    ?: return null
                contentResolver.openOutputStream(uri)?.use { out ->
                    FileInputStream(file).use { input -> input.copyTo(out) }
                }
                "${Environment.DIRECTORY_DOWNLOADS}/$fileName"
            } else {
                @Suppress("DEPRECATION")
                val downloadsDir = Environment.getExternalStoragePublicDirectory(
                    Environment.DIRECTORY_DOWNLOADS
                )
                downloadsDir.mkdirs()
                val dest = File(downloadsDir, fileName)
                file.copyTo(dest, overwrite = true)
                dest.absolutePath
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun uninstallCurrentApp() {
        val intent = Intent(Intent.ACTION_DELETE, Uri.parse("package:$packageName")).apply {
            putExtra("android.intent.extra.UNINSTALL_ALL_USERS", false)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        startActivity(intent)
    }
}
