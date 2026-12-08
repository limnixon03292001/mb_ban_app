package com.example.app_1_ban_app.channel

import android.content.Context
import android.os.Handler
import android.os.Looper
import com.example.app_1_ban_app.apps.InstalledAppsProvider
import com.example.app_1_ban_app.blocking.BlockingConfigStore
import com.example.app_1_ban_app.permissions.PermissionStatusChecker
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * Bridge between Flutter and the native blocking components.
 * Only routes calls; the work happens in the dedicated classes.
 */
class AppBlockerChannelHandler(context: Context) : MethodChannel.MethodCallHandler {

    private val appContext = context.applicationContext
    private val configStore = BlockingConfigStore(appContext)
    private val installedAppsProvider = InstalledAppsProvider(appContext)
    private val permissionChecker = PermissionStatusChecker(appContext)

    private val backgroundExecutor: ExecutorService = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    private var channel: MethodChannel? = null

    fun attach(messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, CHANNEL_NAME).also { it.setMethodCallHandler(this) }
    }

    fun detach() {
        channel?.setMethodCallHandler(null)
        channel = null
        backgroundExecutor.shutdown()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "getInstalledApps" -> getInstalledApps(result)
                "getBlockingConfig" -> result.success(blockingConfig())
                "setBlockedPackages" -> {
                    val packages = call.argument<List<String>>("packages")
                        ?: return result.error("INVALID_ARGUMENT", "'packages' is required", null)
                    configStore.blockedPackages = packages.toSet()
                    result.success(blockingConfig())
                }
                "setProtectionEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled")
                        ?: return result.error("INVALID_ARGUMENT", "'enabled' is required", null)
                    configStore.isProtectionEnabled = enabled
                    result.success(blockingConfig())
                }
                "getPermissionStatus" -> result.success(permissionChecker.getStatus())
                "openAccessibilitySettings" -> {
                    permissionChecker.openAccessibilitySettings()
                    result.success(null)
                }
                "openAppDetailsSettings" -> {
                    permissionChecker.openAppDetailsSettings()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("NATIVE_ERROR", e.message ?: e.toString(), null)
        }
    }

    private fun getInstalledApps(result: MethodChannel.Result) {
        backgroundExecutor.execute {
            try {
                val apps = installedAppsProvider.getLaunchableApps()
                mainHandler.post { result.success(apps) }
            } catch (e: Exception) {
                mainHandler.post { result.error("INSTALLED_APPS_ERROR", e.message ?: e.toString(), null) }
            }
        }
    }

    private fun blockingConfig(): Map<String, Any?> = mapOf(
        "protectionEnabled" to configStore.isProtectionEnabled,
        "blockedPackages" to configStore.blockedPackages.toList(),
        "blockCount" to configStore.blockCount,
        "lastBlockedPackage" to configStore.lastBlockedPackage,
        "lastBlockedAtMillis" to configStore.lastBlockedAtMillis,
    )

    private companion object {
        const val CHANNEL_NAME = "app_blocker/native"
    }
}
