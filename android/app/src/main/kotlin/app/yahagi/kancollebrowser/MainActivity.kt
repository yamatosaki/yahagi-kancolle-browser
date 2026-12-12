package app.yahagi.kancollebrowser

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.os.Build
import android.os.Bundle
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Rect
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.Environment
import android.os.SystemClock
import android.provider.DocumentsContract
import android.provider.MediaStore
import android.provider.Settings
import android.util.Log
import android.view.View
import android.view.ViewGroup
import android.view.PixelCopy
import android.view.ViewTreeObserver
import android.view.WindowManager
import android.webkit.WebSettings
import android.webkit.WebView
import android.widget.FrameLayout
import androidx.annotation.RequiresApi
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import androidx.core.view.ViewCompat
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature
import androidx.webkit.WebSettingsCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterShellArgs
import io.flutter.plugin.common.MethodChannel
import app.yahagi.kancollebrowser.browser.WebViewProxyManager
import app.yahagi.kancollebrowser.browser.GadgetBypassManager
import app.yahagi.kancollebrowser.browser.GadgetBypassWebViewClient
import app.yahagi.kancollebrowser.browser.FixedCanvasScalePolicy
import app.yahagi.kancollebrowser.browser.FixedCanvasScaleApplier
import app.yahagi.kancollebrowser.browser.GameFrameRateManager
import app.yahagi.kancollebrowser.browser.GameMouseWheelChannel
import app.yahagi.kancollebrowser.browser.GameFullscreenChannel
import app.yahagi.kancollebrowser.browser.GameFrameRateBridge
import app.yahagi.kancollebrowser.browser.AndroidGameFrameRateSystemConstraints
import app.yahagi.kancollebrowser.browser.AndroidGameFrameReloadBridge
import app.yahagi.kancollebrowser.browser.GameFrameReloadManager
import app.yahagi.kancollebrowser.browser.GameResourceCacheEngine
import app.yahagi.kancollebrowser.browser.GameResourceCacheIndex
import app.yahagi.kancollebrowser.browser.GameResourceCacheMode
import app.yahagi.kancollebrowser.browser.GameResourceCachePolicy
import app.yahagi.kancollebrowser.browser.GameResourceCacheStore
import app.yahagi.kancollebrowser.browser.HttpUrlConnectionGameResourceFetcher
import app.yahagi.kancollebrowser.browser.OriginCookieManagerChannel
import app.yahagi.kancollebrowser.browser.GameResourceCacheManager
import app.yahagi.kancollebrowser.browser.GameStartupActivityTracker
import app.yahagi.kancollebrowser.browser.GameResourceDownloadCoordinator
import app.yahagi.kancollebrowser.browser.GameResourceNetworkMonitor
import app.yahagi.kancollebrowser.browser.KanxyVpnMonitor
import app.yahagi.kancollebrowser.browser.KanxyDiskResourceCache
import app.yahagi.kancollebrowser.browser.KanxyHttpImageCache
import app.yahagi.kancollebrowser.browser.KanxyHttpProxyMonitor
import app.yahagi.kancollebrowser.browser.KanxyWebSocketObserver
import app.yahagi.kancollebrowser.browser.KanxyWebViewCachePolicy
import app.yahagi.kancollebrowser.browser.KanxyGameRouteState
import app.yahagi.kancollebrowser.browser.KanxyResourceRoute
import app.yahagi.kancollebrowser.browser.hasEnabledKanxy
import app.yahagi.kancollebrowser.browser.isLoopbackHttpProxy
import app.yahagi.kancollebrowser.capture.GameCaptureBridge
import app.yahagi.kancollebrowser.capture.ScreenshotCaptureAttempt
import app.yahagi.kancollebrowser.capture.ScreenshotCapturePolicy
import app.yahagi.kancollebrowser.capture.ScreenshotDestination
import app.yahagi.kancollebrowser.capture.ScreenshotOutput
import app.yahagi.kancollebrowser.capture.ScreenshotScanCleanup
import app.yahagi.kancollebrowser.capture.ScreenshotExport
import app.yahagi.kancollebrowser.capture.ScreenshotExportWorker
import app.yahagi.kancollebrowser.capture.writeLegacyScreenshotExport
import app.yahagi.kancollebrowser.capture.writeScreenshotExport
import app.yahagi.kancollebrowser.capture.ScreenshotViewCandidate
import app.yahagi.kancollebrowser.composition.CompositionImageHandler
import app.yahagi.kancollebrowser.fleet.ShipPortraitChannel
import app.yahagi.kancollebrowser.backup.RecordBackupHandler
import app.yahagi.kancollebrowser.fonts.CustomFontManager
import app.yahagi.kancollebrowser.diagnostics.DiagnosticExportDirectoryHost
import app.yahagi.kancollebrowser.diagnostics.DiagnosticDirectoryPickerUi
import app.yahagi.kancollebrowser.diagnostics.DiagnosticPickerSystemBars
import app.yahagi.kancollebrowser.diagnostics.DiagnosticPlatformHandler
import app.yahagi.kancollebrowser.diagnostics.KanxyDiagnosticChannel
import app.yahagi.kancollebrowser.diagnostics.KanxyDiagnosticStatus
import app.yahagi.kancollebrowser.nativewebview.ActivityNativeGameWebViewHostOperations
import app.yahagi.kancollebrowser.nativewebview.AndroidNativeGameWebViewProfiles
import app.yahagi.kancollebrowser.nativewebview.ActivityWebViewHost
import app.yahagi.kancollebrowser.nativewebview.NativeGameWebViewChannel
import app.yahagi.kancollebrowser.nativewebview.NativeGameWarningDialogChannel
import app.yahagi.kancollebrowser.nativewebview.NativeGameWebViewActivityAttachment
import app.yahagi.kancollebrowser.nativewebview.NativeGameWebViewEngineChannels
import app.yahagi.kancollebrowser.nativewebview.NativeGameWebViewLifecycleObserver
import app.yahagi.kancollebrowser.nativewebview.NativeWebViewActivityStartupCoordinator
import app.yahagi.kancollebrowser.nativewebview.NativeWebViewActivityStartupOutcome
import app.yahagi.kancollebrowser.nativewebview.NativeWebViewProcessState
import app.yahagi.kancollebrowser.nativewebview.NativeWebViewStartupGuard
import app.yahagi.kancollebrowser.nativewebview.SharedPreferencesNativeWebViewStartupStore
import app.yahagi.kancollebrowser.notification.AppNotificationManager
import app.yahagi.kancollebrowser.notification.NotificationProgressService
import app.yahagi.kancollebrowser.notification.NotificationRecoveryReceiver
import app.yahagi.kancollebrowser.display.DisplayCornerChannel
import app.yahagi.kancollebrowser.navigation.AppNavigationChannel
import app.yahagi.kancollebrowser.mods.GameModManager
import app.yahagi.kancollebrowser.subtitles.ShipSubtitleBridge
import java.io.File
import java.io.ByteArrayOutputStream
import java.io.FileOutputStream
import java.net.Proxy
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

class MainActivity : FlutterActivity(), GadgetBypassManager.Host, DiagnosticExportDirectoryHost {
    private var pendingNotificationPermissionResult: MethodChannel.Result? = null
    @Suppress("DEPRECATION")
    override fun getFlutterShellArgs(): FlutterShellArgs {
        val shellArgs = super.getFlutterShellArgs()
        val storedMode = getSharedPreferences(
            GameRenderingModeHcppPolicy.PREFERENCES_NAME,
            Context.MODE_PRIVATE,
        ).getString(GameRenderingModeHcppPolicy.RENDERING_MODE_KEY, null)
        val enableHcpp = GameRenderingModeHcppPolicy.shouldEnable(storedMode)

        shellArgs.remove(FlutterShellArgs.ARG_ENABLE_HCPP_AND_SURFACE_CONTROL)
        if (enableHcpp) {
            shellArgs.add(FlutterShellArgs.ARG_ENABLE_HCPP_AND_SURFACE_CONTROL)
        }
        return shellArgs
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val attr = window.attributes
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                attr.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
            } else {
                attr.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            }
            window.attributes = attr
        }
        enableNativeActivityWebViewIfSelected()
        AppNotificationManager.initChannels(this)
        applyPreferredUiRefreshRate()
    }

    override fun onResume() {
        super.onResume()
        kanxyVpnMonitor?.refresh()
        restoreGameWebViewAudio(force = true)
        gameWindowLayoutChannel?.refresh()
        nativeGameWarningDialogChannel?.setForeground(true)
        gameSurfacesResumed = true
        resetKanxyHttpImageCache()
        reconcileKanxyGameRoute()
        gameFrameRateManager?.setForeground(true)
        nativeWebViewStartup?.setForeground(true)
        gameSurfaceRecoveryTrigger.onResume()
        deferredGameSurfaceRecoveryReason?.let { reason ->
            deferredGameSurfaceRecoveryReason = null
            scheduleGameSurfaceRecovery(reason)
        }
        applyPreferredUiRefreshRate()
        NotificationRecoveryReceiver.restoreInBackground(this)
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) {
            restoreGameWebViewAudio(force = true)
            gameWindowLayoutChannel?.refresh()
        }
    }

    override fun onPause() {
        nativeGameWarningDialogChannel?.setForeground(false)
        gameSurfacesResumed = false
        kanxyHttpImageCache = null
        gameFrameRateManager?.setForeground(false)
        nativeWebViewStartup?.setForeground(false)
        gameSurfaceRecoveryTrigger.onPause()
        if (pendingGameSurfaceRecoveryActions.isNotEmpty()) {
            deferredGameSurfaceRecoveryReason = GameSurfaceRecoveryReason.CONFIGURATION_CHANGED
        }
        pendingGameSurfaceRecoveryActions.forEach(gameSurfaceRecoveryHandler::removeCallbacks)
        pendingGameSurfaceRecoveryActions.clear()
        super.onPause()
    }

    override fun onMultiWindowModeChanged(
        isInMultiWindowMode: Boolean,
        newConfig: Configuration,
    ) {
        super.onMultiWindowModeChanged(isInMultiWindowMode, newConfig)
        gameWindowLayoutChannel?.refresh()
        gameSurfaceRecoveryTrigger.onMultiWindowModeChanged(isInMultiWindowMode)
    }

    override fun onPictureInPictureModeChanged(
        isInPictureInPictureMode: Boolean,
        newConfig: Configuration,
    ) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        gameWindowLayoutChannel?.refresh()
        gameSurfaceRecoveryTrigger.onPictureInPictureModeChanged(isInPictureInPictureMode)
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        gameWindowLayoutChannel?.refresh()
        gameSurfaceRecoveryTrigger.onConfigurationChanged()
        applyPreferredUiRefreshRate()
    }

    private fun applyPreferredUiRefreshRate() {
        val refreshRates = window.decorView.display
            ?.supportedModes
            ?.map { mode -> mode.refreshRate }
            .orEmpty()
        val preferredRefreshRate = UiRefreshRatePolicy.highestSupported(refreshRates)
        val attributes = window.attributes
        if (attributes.preferredRefreshRate == preferredRefreshRate) return
        attributes.preferredRefreshRate = preferredRefreshRate
        window.attributes = attributes
    }

    private companion object {
        const val GAME_AUDIO_CHANNEL = "app.yahagi.kancollebrowser/game_audio"
        const val GAME_CAPTURE_CHANNEL = "app.yahagi.kancollebrowser/game_capture"
        const val SCALE_CHANNEL = "app.webview/fixed_canvas_scaling"
        const val PROXY_CHANNEL = "app.yahagi.kancollebrowser/network_proxy"
        const val GADGET_BYPASS_CHANNEL = "app.yahagi.kancollebrowser/gadget_bypass"
        const val SCREEN_AWAKE_CHANNEL = "app.yahagi.kancollebrowser/screen_awake"
        const val GAME_SCREENSHOT_CHANNEL = "app.yahagi.kancollebrowser/game_screenshot"
        const val GAME_FRAME_RATE_CHANNEL = "app.yahagi.kancollebrowser/game_frame_rate"
        const val GAME_FRAME_RELOAD_CHANNEL = "app.yahagi.kancollebrowser/game_frame_reload"
        const val GAME_STARTUP_ACTIVITY_CHANNEL = "app.yahagi.kancollebrowser/game_startup_activity"
        const val GAME_STARTUP_CHECK_PREFERENCE = "flutter.game.startupCheck"
        const val BATTLE_DAMAGE_ALERT_CHANNEL = "app.yahagi.kancollebrowser/battle_damage_alert"
        const val NOTIFICATION_CHANNEL = "app.yahagi.kancollebrowser/notification"
        const val BACKGROUND_GAME_RETENTION_CHANNEL =
            "app.yahagi.kancollebrowser/background_game_retention"
        const val DIAGNOSTICS_CHANNEL = "app.yahagi.kancollebrowser/diagnostics"
        const val GAME_ENVIRONMENT_CHANNEL = "app.yahagi.kancollebrowser/game_environment"
        const val GAME_RESOURCE_CACHE_CHANNEL = "app.yahagi.kancollebrowser/game_resource_cache"
        const val SCREENSHOT_PERMISSION_REQUEST = 2406
        const val DIAGNOSTIC_DIRECTORY_REQUEST = 2407
        val NATIVE_WEB_VIEW_MAIN_HANDLER by lazy { Handler(Looper.getMainLooper()) }
        // A recreated Activity must share the generation and index with any finishing requests.
        var retainedKanxyDiskCache: KanxyDiskResourceCache? = null
    }

    private var gameCaptureBridge: GameCaptureBridge? = null
    @Volatile private var kanxyWebSocketObserver: KanxyWebSocketObserver? = null
    @Volatile private var kanxyDiagnosticChannel: KanxyDiagnosticChannel? = null
    @Volatile private var kanxyVpnMonitor: KanxyVpnMonitor? = null
    private var kanxyHttpProxyMonitor: KanxyHttpProxyMonitor? = null
    private var verifiedKanxyHttpProxy: Proxy? = null
    @Volatile private var kanxyHttpProxyConfigured = false
    @Volatile private var kanxyResourceRoute: KanxyResourceRoute? = null
    @Volatile private var resourceRouteGeneration = 0L
    @Volatile private var publishedResourceProxy: Proxy? = null
    @Volatile private var kanxyHttpImageCache: KanxyHttpImageCache? = null
    @Volatile private var kanxyHttpImageCacheWebView: WebView? = null
    private var kanxyCacheClearOperation: Any? = null
    private val kanxyHttpImageCacheDetachListener = object : View.OnAttachStateChangeListener {
        override fun onViewAttachedToWindow(view: View) = Unit

        override fun onViewDetachedFromWindow(view: View) {
            if (view === kanxyHttpImageCacheWebView) setKanxyHttpImageCacheWebView(null)
        }
    }
    private var kanxyGameRoute = KanxyGameRouteState()
    private var latestKanxyGameRoute: Pair<Int, Map<String, Any>>? = null
    private var shipPortraitChannel: ShipPortraitChannel? = null
    private val kanxyWebViewCache = KanxyWebViewCachePolicy<WebView>(
        freshCacheMode = WebSettings.LOAD_NO_CACHE,
        readCacheMode = { it.settings.cacheMode },
        writeCacheMode = { view, mode -> view.settings.cacheMode = mode },
        clearMemoryCache = { it.clearCache(false) },
    )
    @Volatile private var webViewProxyManager: WebViewProxyManager? = null
    private var gadgetBypassManager: GadgetBypassManager? = null
    private var gameFrameRateManager: GameFrameRateManager? = null
    private var gameMouseWheelChannel: GameMouseWheelChannel? = null
    private var gameFullscreenChannel: GameFullscreenChannel? = null
    private var gameWindowLayoutChannel: GameWindowLayoutChannel? = null
    private var appNavigationChannel: MethodChannel? = null
    private var displayCornerChannel: MethodChannel? = null
    private var gameFrameReloadManager: GameFrameReloadManager? = null
    private var gameFrameReloadChannel: MethodChannel? = null
    private var gameStartupActivityChannel: MethodChannel? = null
    private val gameStartupPreferences by lazy {
        getSharedPreferences(GameRenderingModeHcppPolicy.PREFERENCES_NAME, Context.MODE_PRIVATE)
    }
    private val gameStartupActivitySetting = GameStartupActivityTracker.Setting {
        try {
            gameStartupPreferences.getBoolean(GAME_STARTUP_CHECK_PREFERENCE, true)
        } catch (_: ClassCastException) {
            true
        }
    }
    private val gameStartupPreferenceListener = SharedPreferences.OnSharedPreferenceChangeListener { _, key ->
        if (key == null || key == GAME_STARTUP_CHECK_PREFERENCE) gameStartupActivitySetting.refresh()
    }
    private var gameModManager: GameModManager? = null
    private var shipSubtitleBridge: ShipSubtitleBridge? = null
    private var gameModChannel: MethodChannel? = null
    private val gadgetBypassClientOwner = Any()
    private var gameResourceCacheEngine: GameResourceCacheEngine? = null
    private var gameResourceCacheManager: GameResourceCacheManager? = null
    @Volatile
    private var gameResourceCacheMode: GameResourceCacheMode = GameResourceCacheMode.TEMPORARY
    private var diagnosticPlatformHandler: DiagnosticPlatformHandler? = null
    private var recordBackupHandler: RecordBackupHandler? = null
    private var customFontManager: CustomFontManager? = null
    private var customFontChannel: MethodChannel? = null
    private val diagnosticDirectoryPickerUi by lazy {
        DiagnosticDirectoryPickerUi(
            systemBars = object : DiagnosticPickerSystemBars {
                override fun showExitControls() {
                    WindowInsetsControllerCompat(window, window.decorView).show(
                        WindowInsetsCompat.Type.systemBars(),
                    )
                }

                override fun restoreImmersiveMode() {
                    WindowInsetsControllerCompat(window, window.decorView).apply {
                        systemBarsBehavior =
                            WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
                        hide(WindowInsetsCompat.Type.systemBars())
                    }
                }
            },
        )
    }
    private var gadgetBypassLayoutListener: ViewTreeObserver.OnGlobalLayoutListener? = null
    
    private val gameSurfaceRecoveryHandler = Handler(Looper.getMainLooper())
    private val pendingGameSurfaceRecoveryActions = mutableListOf<Runnable>()
    private var gameSurfacesResumed = false
    private var deferredGameSurfaceRecoveryReason: GameSurfaceRecoveryReason? = null
    private val gameSurfaceRecoveryTrigger = GameSurfaceRecoveryTrigger(
        ::scheduleGameSurfaceRecovery,
    )
    private var boundWebView: WebView? = null
    private var fixedCanvasLayoutListener: View.OnLayoutChangeListener? = null
    private val fixedCanvasScalePolicy = FixedCanvasScalePolicy()
    private val fixedCanvasScaleApplier = FixedCanvasScaleApplier()
    private var fixedCanvasContentWidth: Int = 1200
    private var fixedCanvasContentHeight: Int = 720
    private var pendingScreenshotResult: MethodChannel.Result? = null
    private var compositionImageHandler: CompositionImageHandler? = null
    private var compositionImageChannel: MethodChannel? = null
    private var activeScreenshotResult: MethodChannel.Result? = null
    private var activeScreenshotOutput: ScreenshotOutput? = null
    private val screenshotExportHandler = Handler(Looper.getMainLooper())
    private val screenshotExportWorker = ScreenshotExportWorker(
        dispatchMain = { action -> screenshotExportHandler.post(action) },
        reportFailure = { error -> Log.w("YahagiScreenshot", "Screenshot cleanup failed", error) },
    )
    private val nativeWebViewHandler = Handler(Looper.getMainLooper())
    private var nativeWebViewStartupTimeout: Runnable? = null
    private var nativeWebViewStartup: NativeWebViewActivityStartupCoordinator? = null
    private var nativeGameWebViewHost: ActivityWebViewHost? = null
    private val gameWebViewAudioState = GameWebViewAudioState<WebView>()
    private var nativeGameWarningDialogChannel: NativeGameWarningDialogChannel? = null
    private var activityRestartRequested = false
    private var nativeGameWebViewChannel: NativeGameWebViewChannel? = null
    private var nativeGameWebViewAttachment: NativeGameWebViewActivityAttachment? = null

    private fun attachNativeGameWebViewChannel(channel: NativeGameWebViewChannel) {
        nativeGameWebViewAttachment = channel.attachActivity(
            dispatchToMain = { operation ->
                if (Looper.myLooper() == Looper.getMainLooper()) {
                    operation()
                } else {
                    check(NATIVE_WEB_VIEW_MAIN_HANDLER.post(operation)) {
                        "The native WebView main-thread dispatcher rejected an operation"
                    }
                }
            },
            lifecycleObserver = object : NativeGameWebViewLifecycleObserver {
                override fun onCreated() {
                    // The replacement must inherit the last effective audio
                    // target while it is still blank, before its first load.
                    restoreGameWebViewAudio()
                    runCatching { shipSubtitleBridge?.ensureInstalled() }
                    // The native host is now discoverable under decorView. Reapply
                    // the existing request client stack to this single WebView.
                    ensureGadgetBypassWrap()
                    // Install the frame bridge while this WebView is still blank so
                    // document-start injection is active for the first DMM load.
                    gameFrameReloadManager?.configure()
                }

                override fun onPageStarted() {
                    resetKanxyHttpImageCache()
                    kanxyWebSocketObserver?.onPageStarted(nativeGameWebViewHost?.currentWebView)
                    // Keep the current canvas binding until the new document is
                    // positively classified as game or web by the injected script.
                    // Its URL can be unchanged on reload; a fit in the old
                    // document must not absorb the new document's fit request.
                    fixedCanvasScaleApplier.cancel()
                    fixedCanvasScalePolicy.reset()
                }

                override fun onPageFinished() {
                    nativeWebViewStartup?.onPageFinished()
                }

                override fun onRenderProcessGone() {
                    setKanxyHttpImageCacheWebView(null)
                    kanxyWebSocketObserver?.detach()
                    nativeWebViewStartup?.onRenderProcessGone()
                }

                override fun onDestroyed() {
                    setKanxyHttpImageCacheWebView(null)
                    kanxyWebSocketObserver?.detach()
                    kanxyWebViewCache.update(null, null)
                }

                override fun onCreateFailed() {
                    nativeWebViewStartup?.onCreateFailed()
                }
            },
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        gameStartupPreferences.registerOnSharedPreferenceChangeListener(gameStartupPreferenceListener)
        gameStartupActivitySetting.refresh()
        disposeKanxyIntegration()
        val diagnosticsChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, DIAGNOSTICS_CHANNEL)
        val kanxyDiagnostics = KanxyDiagnosticChannel(diagnosticsChannel)
        kanxyDiagnosticChannel = kanxyDiagnostics
        kanxyWebSocketObserver = KanxyWebSocketObserver(kanxyDiagnostics::record)
        shipSubtitleBridge?.dispose()
        shipSubtitleBridge = ShipSubtitleBridge(
            this,
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger,
                "app.yahagi.kancollebrowser/ship_subtitles"),
        )

        appNavigationChannel?.setMethodCallHandler(null)
        appNavigationChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            AppNavigationChannel.METHOD_CHANNEL_NAME,
        ).also {
            it.setMethodCallHandler(AppNavigationChannel { moveTaskToBack(true) })
        }

        displayCornerChannel?.setMethodCallHandler(null)
        displayCornerChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            DisplayCornerChannel.METHOD_CHANNEL_NAME,
        ).also {
            it.setMethodCallHandler(
                DisplayCornerChannel { window.decorView.rootWindowInsets },
            )
        }

        recordBackupHandler?.dispose()
        recordBackupHandler = RecordBackupHandler(this, launch = { intent, requestCode ->
            @Suppress("DEPRECATION")
            startActivityForResult(intent, requestCode)
        }).also { handler ->
            MethodChannel(
                flutterEngine.dartExecutor.binaryMessenger,
                RecordBackupHandler.CHANNEL,
            ).setMethodCallHandler(handler)
        }

        disposeCustomFonts()
        customFontManager = CustomFontManager(this).also { handler ->
            customFontChannel = MethodChannel(
                flutterEngine.dartExecutor.binaryMessenger,
                CustomFontManager.CHANNEL,
            ).also { it.setMethodCallHandler(handler) }
        }

        gameMouseWheelChannel?.dispose()
        gameMouseWheelChannel = GameMouseWheelChannel(flutterEngine)
        gameFullscreenChannel?.dispose()
        gameFullscreenChannel = GameFullscreenChannel(this, flutterEngine)
        gameWindowLayoutChannel?.dispose()
        gameWindowLayoutChannel = GameWindowLayoutChannel(this, flutterEngine)
        nativeGameWarningDialogChannel?.dispose()
        nativeGameWarningDialogChannel = NativeGameWarningDialogChannel(this, flutterEngine) {
            nativeGameWebViewHost?.currentWebView
        }

        compositionImageHandler?.dispose()
        val imageHandler = CompositionImageHandler(
            this,
            hasStoragePermission = {
                ContextCompat.checkSelfPermission(
                    this,
                    Manifest.permission.WRITE_EXTERNAL_STORAGE,
                ) == PackageManager.PERMISSION_GRANTED
            },
            requestStoragePermission = {
                if (pendingScreenshotResult == null) {
                    ActivityCompat.requestPermissions(
                        this,
                        arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE),
                        SCREENSHOT_PERMISSION_REQUEST,
                    )
                }
            },
        )
        compositionImageHandler = imageHandler
        compositionImageChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CompositionImageHandler.CHANNEL_NAME,
        ).also { it.setMethodCallHandler(imageHandler) }

        val nativeChannel = NativeGameWebViewEngineChannels.acquire(flutterEngine)
        nativeGameWebViewChannel = nativeChannel
        attachNativeGameWebViewChannel(nativeChannel)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            OriginCookieManagerChannel.METHOD_CHANNEL_NAME,
        ).setMethodCallHandler(OriginCookieManagerChannel())

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            GAME_ENVIRONMENT_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "restartActivity" -> {
                    result.success(null)
                    requestActivityRestart()
                }
                else -> result.notImplemented()
            }
        }
        
        val resourceCacheRoot = File(filesDir, "game_resource_cache")
        val kanxyCacheRoot = File(filesDir, "kanxy_resource_cache")
        val kanxyDiskCache = retainedKanxyDiskCache ?: KanxyDiskResourceCache(
            GameResourceCacheStore(
                kanxyCacheRoot,
                GameResourceCacheIndex(File(kanxyCacheRoot, "index.json")),
                maxBytes = 512L * 1024 * 1024,
                reliableFileIdentity = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O,
            ),
        ).also { retainedKanxyDiskCache = it }
        val resourceEngine = GameResourceCacheEngine(
            GameResourceCacheStore(
                resourceCacheRoot,
                GameResourceCacheIndex(File(resourceCacheRoot, "index.json")),
                reliableFileIdentity = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O,
                policyProvider = {
                    if (gameResourceCacheMode == GameResourceCacheMode.TEMPORARY) {
                        GameResourceCachePolicy(
                            maxBytes = GameResourceCacheStore.TEMPORARY_MAX_BYTES,
                            maxIdleAgeMs = GameResourceCacheStore.TEMPORARY_MAX_IDLE_AGE_MS,
                        )
                    } else {
                        GameResourceCachePolicy(
                            maxBytes = GameResourceCacheStore.DEFAULT_MAX_BYTES,
                        )
                    }
                },
            ),
            HttpUrlConnectionGameResourceFetcher(
                proxyProvider = {
                    if (isKanxyVpnActive()) null else webViewProxyManager?.currentNativeProxy()
                },
                temporaryDirectory = cacheDir.resolve("resource-downloads"),
            ),
            kanxyHttpImageCache = ::currentKanxyHttpImageCache,
            resourceRouteGeneration = { resourceRouteGeneration },
            kanxyDiskCache = kanxyDiskCache,
        ) {
            // The proxy manager publishes its effective proxy before calling us to reconcile caches.
            if (useFreshGameResources() || isKanxyVpnActive() ||
                webViewProxyManager?.currentNativeProxy() != publishedResourceProxy
            ) GameResourceCacheMode.NONE else gameResourceCacheMode
        }
        gameResourceCacheEngine = resourceEngine
        val resourceNetworkMonitor = GameResourceNetworkMonitor(context)
        val resourceCoordinator = GameResourceDownloadCoordinator(
            resourceEngine,
            { gameResourceCacheMode },
            File(resourceCacheRoot, "download_state.json"),
            networkProvider = resourceNetworkMonitor::state,
            preloadBlockedByProxy = ::useFreshGameResources,
        )
        val resourceManager = GameResourceCacheManager(
            resourceEngine,
            resourceCoordinator,
            { gameResourceCacheMode },
            ::onGameResourceCacheModeChanged,
            resourceNetworkMonitor,
            {
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.O
            },
        )
        resourceNetworkMonitor.start(resourceCoordinator::onNetworkChanged)
        gameResourceCacheManager = resourceManager
        val httpMonitor = KanxyHttpProxyMonitor(
            CoroutineScope(Dispatchers.Main.immediate),
            isKanxyInstalled = { packageManager.hasEnabledKanxy() },
            onChanged = { proxy ->
                if (kanxyHttpProxyMonitor != null) {
                    verifiedKanxyHttpProxy = proxy
                    if (updateKanxyResourceRoute()) resourceCoordinator.onNetworkChanged()
                }
            },
            onDiagnostic = kanxyDiagnostics::record,
        )
        kanxyHttpProxyMonitor = httpMonitor
        webViewProxyManager = WebViewProxyManager(context) { proxy ->
            if (kanxyHttpProxyMonitor === httpMonitor) {
                val configured = isLoopbackHttpProxy(proxy) && packageManager.hasEnabledKanxy()
                val cachePolicyChanged = kanxyHttpProxyConfigured != configured
                kanxyHttpProxyConfigured = configured
                if (cachePolicyChanged || publishedResourceProxy != proxy) resourceRouteGeneration++
                val routeChanged = updateKanxyResourceRoute()
                publishedResourceProxy = proxy
                if (cachePolicyChanged && !routeChanged) configureKanxyWebView()
                if (routeChanged || cachePolicyChanged) {
                    resourceCoordinator.onNetworkChanged()
                }
                httpMonitor.setProxy(proxy)
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            PROXY_CHANNEL,
        ).setMethodCallHandler(webViewProxyManager)
        shipPortraitChannel = ShipPortraitChannel(flutterEngine.dartExecutor.binaryMessenger, false)
        val kanxyMonitor = KanxyVpnMonitor(this) { active ->
            Log.i("YahagiKanxy", "Kanxy VPN resource routing active=$active")
            // The monitor only reports the initial sample or a changed Android VPN network.
            kanxyGameRoute.observe(active, renewActive = active)
            if (updateKanxyResourceRoute(refreshVpn = active)) resourceCoordinator.onNetworkChanged()
            reconcileKanxyGameRoute()
        }
        kanxyVpnMonitor = kanxyMonitor
        kanxyMonitor.start()
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            GAME_RESOURCE_CACHE_CHANNEL,
        ).setMethodCallHandler(resourceManager)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            GAME_AUDIO_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "isSupported" -> result.success(
                    WebViewFeature.isFeatureSupported(WebViewFeature.MUTE_AUDIO),
                )
                "setMuted" -> {
                    val muted = call.argument<Boolean>("muted")
                    if (muted == null) {
                        result.error("invalid_argument", "muted must be a boolean", null)
                        return@setMethodCallHandler
                    }
                    setGameWebViewMuted(muted, result)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SCREEN_AWAKE_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "isEnabled" -> result.success(
                    window.attributes.flags and
                        WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON != 0,
                )
                "setEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled")
                    if (enabled == null) {
                        result.error("invalid_argument", "enabled must be a boolean", null)
                        return@setMethodCallHandler
                    }
                    if (enabled) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            GAME_SCREENSHOT_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "captureWebView" -> captureGameWebView(result, ScreenshotOutput.GALLERY)
                "captureWebViewPreview" ->
                    captureGameWebView(result, ScreenshotOutput.MEMORY_PREVIEW)
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            BATTLE_DAMAGE_ALERT_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "alert" -> {
                    val severity = call.argument<String>("severity")
                    if (severity == null ||
                        severity !in setOf("moderate", "heavy")
                    ) {
                        result.error(
                            "invalid_argument",
                            "severity must be moderate or heavy",
                            null,
                        )
                        return@setMethodCallHandler
                    }
                    result.success(BattleDamageVibrator.alert(this, severity))
                }
                "cancel" -> result.success(BattleDamageVibrator.cancel(this))
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            NOTIFICATION_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "applySnapshot" -> {
                    val snapshot = call.arguments as? Map<*, *>
                    if (snapshot == null) {
                        result.error("invalid_argument", "notification snapshot required", null)
                    } else {
                        runCatching { AppNotificationManager.applySnapshot(this, snapshot) }
                            .onSuccess(result::success)
                            .onFailure {
                                result.error("apply_failed", it.message, it.javaClass.simpleName)
                            }
                    }
                }
                "getCapabilities" -> {
                    val notificationsGranted = Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
                        ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.POST_NOTIFICATIONS,
                        ) == PackageManager.PERMISSION_GRANTED
                    result.success(
                        mapOf(
                            "notificationsGranted" to notificationsGranted,
                            "exactAlarmsGranted" to AppNotificationManager.canScheduleExactAlarms(this),
                            "channelsEnabled" to AppNotificationManager.channelsEnabled(this),
                        ),
                    )
                }
                "requestNotificationPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        val hasPermission = ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.POST_NOTIFICATIONS,
                        ) == PackageManager.PERMISSION_GRANTED
                        if (hasPermission) {
                            result.success(true)
                        } else if (pendingNotificationPermissionResult != null) {
                            result.error("request_in_progress", "notification permission request already active", null)
                        } else {
                            pendingNotificationPermissionResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                1001,
                            )
                        }
                    } else {
                        result.success(true)
                    }
                }
                "requestExactAlarmPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        startActivity(
                            Intent(
                                Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                                Uri.parse("package:$packageName"),
                            ),
                        )
                    }
                    result.success(null)
                }
                "openSystemNotificationSettings" -> {
                    val settingsIntent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                            putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        }
                    } else {
                        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                    }
                    startActivity(settingsIntent)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            BACKGROUND_GAME_RETENTION_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "setRetaining" -> {
                    val retaining = call.argument<Boolean>("retaining")
                    if (retaining == null) {
                        result.error("invalid_argument", "retaining is required", null)
                    } else {
                        NotificationProgressService.setSessionRetention(this, retaining) { error ->
                            if (error == null) {
                                result.success(null)
                            } else {
                                result.error(
                                    "retention_failed",
                                    error.message,
                                    error.javaClass.simpleName,
                                )
                            }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }

        val diagnosticHandler = DiagnosticPlatformHandler(applicationContext, this)
        diagnosticPlatformHandler = diagnosticHandler
        diagnosticsChannel.setMethodCallHandler { call, result ->
            if (call.method != "setKanxyRecording") {
                diagnosticHandler.onMethodCall(call, result)
            } else {
                val enabled = call.arguments as? Boolean
                if (enabled == null) {
                    result.error("invalid_request", null, null)
                } else {
                    val starting = enabled && !kanxyDiagnostics.recording
                    kanxyDiagnostics.setRecording(enabled)
                    if (starting) {
                        kanxyDiagnostics.record(kanxyRouteDiagnostic())
                        kanxyHttpProxyMonitor?.diagnosticStatus?.let(kanxyDiagnostics::record)
                    }
                    result.success(null)
                }
            }
        }

        val captureChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            GAME_CAPTURE_CHANNEL,
        )
        gameCaptureBridge = GameCaptureBridge(this, captureChannel)
        captureChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "isSupported" -> result.success(
                    gameCaptureBridge?.isSupported() == true,
                )
                "configure" -> {
                    val enabled = call.argument<Boolean>("enabled")
                    val script = call.argument<String>("script")
                    if (enabled == null || script == null) {
                        result.error(
                            "invalid_argument",
                            "enabled and script are required.",
                            null,
                        )
                        return@setMethodCallHandler
                    }
                    configureKanxyWebView()
                    gameCaptureBridge?.configure(enabled, script, result)
                        ?: result.error(
                            "capture_unavailable",
                            "The capture bridge is not available.",
                            null,
                        )
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SCALE_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "bindFixedCanvas" -> {
                    val contentWidth = call.argument<Int>("contentWidth") ?: 1200
                    val contentHeight = call.argument<Int>("contentHeight") ?: 720
                    setFixedCanvasScaling(contentWidth, contentHeight, result)
                }
                "releaseFixedCanvas" -> releaseFixedCanvasScaling(result)
                "cancelPendingFit" -> {
                    // Navigation invalidates calibration without releasing the
                    // current game binding or changing its viewport settings.
                    fixedCanvasScaleApplier.cancel()
                    fixedCanvasScalePolicy.reset()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        val bypassManager = GadgetBypassManager(context, this)
        gadgetBypassManager = bypassManager
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            GADGET_BYPASS_CHANNEL,
        ).setMethodCallHandler(bypassManager)

        val frameRateManager = GameFrameRateManager(
            GameFrameRateBridge(this).apply { setForeground(gameSurfacesResumed) },
            AndroidGameFrameRateSystemConstraints(this),
        )
        gameFrameRateManager = frameRateManager
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            GAME_FRAME_RATE_CHANNEL,
        ).setMethodCallHandler(frameRateManager)

        gameFrameReloadManager?.dispose()
        gameFrameReloadChannel?.setMethodCallHandler(null)
        val frameReloadChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            GAME_FRAME_RELOAD_CHANNEL,
        )
        val frameReloadBridge = AndroidGameFrameReloadBridge(
            this,
            onFrameReloadDispatch = { webView ->
                resetKanxyHttpImageCache()
                startupActivityTracker(webView)?.startFrameReload()
            },
        ) { result ->
            frameReloadChannel.invokeMethod("shortcutResult", result)
        }
        gameStartupActivityChannel?.setMethodCallHandler(null)
        gameStartupActivityChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            GAME_STARTUP_ACTIVITY_CHANNEL,
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                if (call.method != "snapshot") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val nativeActivity = (call.arguments as? Map<*, *>)?.get("nativeActivity") as? Boolean
                if (nativeActivity == null) {
                    result.error("invalid_arguments", "nativeActivity must be a bool.", null)
                    return@setMethodCallHandler
                }
                if (!gameStartupActivitySetting.enabled) {
                    result.success(null)
                    return@setMethodCallHandler
                }
                val webView = startupActivityWebView(nativeActivity)
                result.success(webView?.let(::startupActivityTracker)?.snapshot()?.toMap())
            }
        }
        val frameReloadManager = GameFrameReloadManager(frameReloadBridge)
        gameFrameReloadManager = frameReloadManager
        gameFrameReloadChannel = frameReloadChannel
        latestKanxyGameRoute?.let { frameReloadChannel.invokeMethod("kanxyRouteChanged", it.second) }
        var pendingKanxyReload: Pair<Int, Any>? = null
        frameReloadChannel.setMethodCallHandler { call, result ->
            if (call.method == "clearKanxyCacheAndReload") {
                clearKanxyCacheAndReload(kanxyDiskCache, frameReloadBridge, result)
                return@setMethodCallHandler
            }
            if (call.method == "cancelKanxyGameFrameReload") {
                if (pendingKanxyReload?.first == call.argument<Int>("generation")) {
                    pendingKanxyReload = null
                }
                result.success(null)
                return@setMethodCallHandler
            }
            if (call.method == "reloadKanxyGameFrame") {
                val generation = call.argument<Int>("generation")
                if (generation == null || pendingKanxyReload != null) {
                    result.success("blocked")
                    return@setMethodCallHandler
                }
                val request = generation to Any()
                pendingKanxyReload = request
                frameReloadBridge.reloadWhen(
                    canDispatch = {
                        val httpSelected = kanxyHttpProxyConfigured && !isKanxyVpnActive()
                        val verifiedHttp = kanxyResourceRoute?.proxy
                        val httpReady = verifiedHttp != null && verifiedHttp == webViewProxyManager?.currentNativeProxy()
                        pendingKanxyReload === request &&
                            (!httpSelected || httpReady) &&
                            kanxyGameRoute.canReload(generation, httpSelected) &&
                            gameSurfacesResumed && !isFinishing && !isDestroyed &&
                            (Build.VERSION.SDK_INT < Build.VERSION_CODES.N || !isInPictureInPictureMode) &&
                            gameAudioWebViews().singleOrNull()?.isShown == true
                    },
                    beforeDispatch = {
                        // An iframe reload can reuse the old main.js from Blink's RAM cache.
                        gameAudioWebViews().singleOrNull()?.clearCache(false)
                    },
                ) { status, _ ->
                    if (pendingKanxyReload === request) pendingKanxyReload = null
                    Log.i("YahagiKanxy", "Game route refresh generation=$generation result=$status")
                    result.success(status)
                }
                return@setMethodCallHandler
            }
            // Both WebView hosts await this call before first navigation. Bind
            // the document-start bridges and the Kanxy script fallback here.
            if (call.method == "configure") {
                runCatching { ensureGadgetBypassWrap() }
                latestKanxyGameRoute?.let { frameReloadChannel.invokeMethod("kanxyRouteChanged", it.second) }
            }
            frameReloadManager.onMethodCall(call, result)
        }
        disposeGameMods()
        var lastPortraitToken: String? = null
        val mods = GameModManager(this, frameReloadBridge, kanxyRoute = { kanxyResourceRoute }) {
            installGadgetBypassLayoutListener()
            ensureGadgetBypassWrap()
            val token = gameModManager?.portraitToken()
            if (token != null && token != lastPortraitToken) {
                lastPortraitToken = token
                gameModChannel?.invokeMethod("portraitsChanged", null)
            }
        }
        gameModManager = mods
        gameModChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            GameModManager.CHANNEL,
        ).also { it.setMethodCallHandler(mods) }
        installGadgetBypassLayoutListener()
        ensureGadgetBypassWrap()
    }

    override fun onDestroy() {
        gameStartupPreferences.unregisterOnSharedPreferenceChangeListener(gameStartupPreferenceListener)
        kanxyWebSocketObserver?.retireLegacyWebView(nativeGameWebViewHost?.currentWebView)
        disposeKanxyIntegration()
        gameWindowLayoutChannel?.dispose()
        gameWindowLayoutChannel = null
        nativeGameWarningDialogChannel?.dispose()
        nativeGameWarningDialogChannel = null
        fixedCanvasScaleApplier.cancel()
        disposeCustomFonts()
        disposeGameMods()
        appNavigationChannel?.setMethodCallHandler(null)
        appNavigationChannel = null
        displayCornerChannel?.setMethodCallHandler(null)
        displayCornerChannel = null
        gameFullscreenChannel?.dispose()
        gameFullscreenChannel = null
        disposeCompositionImageHandler()
        val nativeChannel = nativeGameWebViewChannel
        val nativeAttachment = nativeGameWebViewAttachment
        if (nativeChannel != null && nativeAttachment != null) {
            nativeChannel.detachActivity(nativeAttachment)
        }
        nativeGameWebViewAttachment = null
        nativeGameWebViewHost = null
        nativeWebViewStartup?.close()
        nativeWebViewStartup = null
        pendingGameSurfaceRecoveryActions.forEach(
            gameSurfaceRecoveryHandler::removeCallbacks,
        )
        pendingGameSurfaceRecoveryActions.clear()
        removeGadgetBypassLayoutListener()
        gameCaptureBridge?.dispose()
        gameCaptureBridge = null
        webViewProxyManager?.dispose()
        webViewProxyManager = null
        gadgetBypassManager = null
        gameResourceCacheManager?.dispose()
        gameResourceCacheManager = null
        gameResourceCacheEngine = null
        gameFrameRateManager?.dispose()
        shipSubtitleBridge?.dispose()
        shipSubtitleBridge = null
        gameFrameRateManager = null
        gameFrameReloadManager?.dispose()
        gameFrameReloadManager = null
        gameFrameReloadChannel?.setMethodCallHandler(null)
        gameFrameReloadChannel = null
        gameStartupActivityChannel?.setMethodCallHandler(null)
        gameStartupActivityChannel = null
        diagnosticPlatformHandler?.dispose()
        diagnosticPlatformHandler = null
        recordBackupHandler?.dispose()
        recordBackupHandler = null
        fixedCanvasLayoutListener?.let { listener ->
            boundWebView?.removeOnLayoutChangeListener(listener)
        }
        fixedCanvasLayoutListener = null
        boundWebView = null
        fixedCanvasScalePolicy.reset()
        pendingScreenshotResult?.error(
            "activity_destroyed",
            "The screenshot request was cancelled.",
            null,
        )
        pendingScreenshotResult = null
        screenshotExportWorker.close()
        activeScreenshotResult?.error(
            "activity_destroyed",
            "The screenshot request was cancelled.",
            null,
        )
        activeScreenshotResult = null
        activeScreenshotOutput = null
        super.onDestroy()
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        gameStartupPreferences.unregisterOnSharedPreferenceChangeListener(gameStartupPreferenceListener)
        kanxyWebSocketObserver?.retireLegacyWebView(nativeGameWebViewHost?.currentWebView)
        disposeKanxyIntegration()
        gameWindowLayoutChannel?.dispose()
        gameWindowLayoutChannel = null
        nativeGameWarningDialogChannel?.dispose()
        nativeGameWarningDialogChannel = null
        fixedCanvasScaleApplier.cancel()
        disposeCustomFonts()
        disposeGameMods()
        appNavigationChannel?.setMethodCallHandler(null)
        appNavigationChannel = null
        displayCornerChannel?.setMethodCallHandler(null)
        displayCornerChannel = null
        gameFullscreenChannel?.dispose()
        gameFullscreenChannel = null
        gameMouseWheelChannel?.dispose()
        gameMouseWheelChannel = null
        gameFrameReloadManager?.dispose()
        gameFrameReloadManager = null
        gameFrameReloadChannel?.setMethodCallHandler(null)
        gameFrameReloadChannel = null
        gameStartupActivityChannel?.setMethodCallHandler(null)
        gameStartupActivityChannel = null
        disposeCompositionImageHandler()
        val nativeChannel = nativeGameWebViewChannel
        val nativeAttachment = nativeGameWebViewAttachment
        if (nativeChannel != null && nativeAttachment != null) {
            nativeChannel.detachActivity(nativeAttachment)
        }
        nativeGameWebViewAttachment = null
        nativeGameWebViewChannel = null
        if (shouldDestroyEngineWithHost()) {
            NativeGameWebViewEngineChannels.destroy(flutterEngine)
        }
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun disposeCustomFonts() {
        customFontChannel?.setMethodCallHandler(null)
        customFontChannel = null
        customFontManager?.dispose()
        customFontManager = null
    }

    private fun disposeCompositionImageHandler() {
        compositionImageHandler?.dispose()
        compositionImageHandler = null
        compositionImageChannel?.setMethodCallHandler(null)
        compositionImageChannel = null
    }

    private fun disposeGameMods() {
        gameModChannel?.setMethodCallHandler(null)
        gameModChannel = null
        gameModManager?.dispose()
        gameModManager = null
    }

    private fun enableNativeActivityWebViewIfSelected() {
        val preferences = getSharedPreferences(
            GameRenderingModeHcppPolicy.PREFERENCES_NAME,
            Context.MODE_PRIVATE,
        )
        val storedMode = try {
            preferences.getString(GameRenderingModeHcppPolicy.RENDERING_MODE_KEY, null)
        } catch (_: Exception) {
            null
        }
        val startup = NativeWebViewActivityStartupCoordinator(
            guard = NativeWebViewStartupGuard(
                SharedPreferencesNativeWebViewStartupStore(preferences),
                NativeWebViewProcessState.sessionId,
            ),
            nowMs = SystemClock::elapsedRealtime,
            scheduleTimeout = ::scheduleNativeWebViewStartupTimeout,
            cancelTimeout = ::cancelNativeWebViewStartupTimeout,
            requestRestart = ::requestActivityRestart,
        )
        nativeWebViewStartup = startup
        startup.setForeground(gameSurfacesResumed)
        val nativeChannel = nativeGameWebViewChannel ?: return
        val nativeAttachment = nativeGameWebViewAttachment ?: return
        when (val outcome = startup.begin(storedMode)) {
            NativeWebViewActivityStartupOutcome.StartHost -> Unit
            is NativeWebViewActivityStartupOutcome.Unavailable -> {
                nativeChannel.attachUnavailable(nativeAttachment, outcome)
                return
            }
        }

        val contentRoot = findViewById<FrameLayout>(android.R.id.content)
        if (contentRoot == null) {
            startup.onCreateFailed()
            nativeChannel.attachUnavailable(
                nativeAttachment,
                nativeHostStartupFailure("The Activity content root is unavailable."),
            )
            return
        }
        val host = try {
            ActivityWebViewHost(
                this,
                contentRoot,
                nativeChannel.eventSinkFor(nativeAttachment),
                ::applyNativeGamePresentation,
                onWebViewRetiring = { view ->
                    try {
                        gameCaptureBridge?.onWebViewRetiring(view)
                    } finally {
                        nativeGameWarningDialogChannel?.onWebViewRetiring(view)
                    }
                },
                startupChecksEnabled = { gameStartupActivitySetting.enabled },
            )
        } catch (error: Exception) {
            startup.onCreateFailed()
            nativeChannel.attachUnavailable(
                nativeAttachment,
                nativeHostStartupFailure(error.message ?: "Unable to construct the native WebView host."),
            )
            return
        }
        try {
            nativeChannel.attachHost(
                nativeAttachment,
                ActivityNativeGameWebViewHostOperations(
                    host,
                ),
            )
            nativeGameWebViewHost = host
        } catch (error: Exception) {
            startup.onCreateFailed()
            nativeChannel.attachUnavailable(
                nativeAttachment,
                nativeHostStartupFailure(error.message ?: "Unable to attach the native WebView host."),
            )
        }
    }

    private fun nativeHostStartupFailure(message: String) =
        NativeWebViewActivityStartupOutcome.Unavailable(
            "native_webview_startup_failed",
            message,
        )

    private fun scheduleNativeWebViewStartupTimeout(delayMs: Long, callback: () -> Unit) {
        cancelNativeWebViewStartupTimeout()
        val timeout = Runnable(callback)
        nativeWebViewStartupTimeout = timeout
        nativeWebViewHandler.postDelayed(timeout, delayMs)
    }

    private fun cancelNativeWebViewStartupTimeout() {
        nativeWebViewStartupTimeout?.let(nativeWebViewHandler::removeCallbacks)
        nativeWebViewStartupTimeout = null
    }

    private fun requestActivityRestart() {
        if (activityRestartRequested || isFinishing || isDestroyed) return
        activityRestartRequested = true
        nativeWebViewHandler.post {
            if (!isFinishing && !isDestroyed) recreate()
        }
    }

    override fun openDiagnosticExportDirectory(initialUri: Uri?) {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && initialUri != null) {
                putExtra(DocumentsContract.EXTRA_INITIAL_URI, initialUri)
            }
        }
        diagnosticDirectoryPickerUi.open {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, DIAGNOSTIC_DIRECTORY_REQUEST)
        }
    }

    @Deprecated("Deprecated in Android")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (customFontManager?.onActivityResult(requestCode, resultCode, data) == true) return
        if (gameModManager?.onActivityResult(requestCode, resultCode, data) == true) return
        if (recordBackupHandler?.onActivityResult(requestCode, resultCode, data) == true) return
        if (requestCode != DIAGNOSTIC_DIRECTORY_REQUEST) return
        diagnosticDirectoryPickerUi.finish()
        diagnosticPlatformHandler?.onDirectorySelected(
            data?.data?.takeIf { resultCode == Activity.RESULT_OK },
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 1001) {
            pendingNotificationPermissionResult?.success(
                grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED,
            )
            pendingNotificationPermissionResult = null
            return
        }
        if (requestCode != SCREENSHOT_PERMISSION_REQUEST) return

        val granted = permissions.indices.any { index ->
            permissions[index] == Manifest.permission.WRITE_EXTERNAL_STORAGE &&
                grantResults.getOrNull(index) == PackageManager.PERMISSION_GRANTED
        }
        compositionImageHandler?.onStoragePermissionResult(granted)
        val result = pendingScreenshotResult ?: return
        pendingScreenshotResult = null
        if (granted) {
            captureGameWebView(result)
        } else {
            result.error(
                "storage_permission_denied",
                "Storage permission is required to save screenshots to the gallery.",
                null,
            )
        }
    }

    override fun onBypassEnabledChanged(enabled: Boolean) {
        if (enabled) {
            installGadgetBypassLayoutListener()
            ensureGadgetBypassWrap()
        } else if (gameResourceCacheMode == GameResourceCacheMode.NONE && gameModManager == null) {
            restoreGadgetBypassClient()
            removeGadgetBypassLayoutListener()
        }
    }

    private fun ensureGadgetBypassWrap() {
        // PlatformView discovery must work even without the request wrapper.
        // Successful same-view layout callbacks are coalesced by the state.
        restoreGameWebViewAudio()
        runCatching { shipSubtitleBridge?.ensureInstalled() }
        configureKanxyWebView()
        if (!WebViewFeature.isFeatureSupported(WebViewFeature.GET_WEB_VIEW_CLIENT)) return
        val manager = gadgetBypassManager ?: return
        if (!manager.enabled && gameResourceCacheMode == GameResourceCacheMode.NONE && gameModManager == null) return

        val webView = gameAudioWebViews().singleOrNull() ?: return

        val current = WebViewCompat.getWebViewClient(webView)
        if (current is GadgetBypassWebViewClient && current.ownerToken === gadgetBypassClientOwner) return
        val originalClient = if (current is GadgetBypassWebViewClient) current.originalClient else current
        // Bind to the actual view on the UI thread, before interception starts on WebView's I/O thread.
        val cookieManager = runCatching { AndroidNativeGameWebViewProfiles.cookiesFor(webView) }
            .getOrNull() ?: return

        // AndroidX 1.16 exposes this documented feature but omits it from its StringDef.
        @SuppressLint("WrongConstant")
        val cookieInterceptSupported = runCatching {
            if (!WebViewFeature.isFeatureSupported(WebViewFeature.COOKIE_INTERCEPT)) false
            else {
                WebSettingsCompat.setCookiesIncludedInShouldInterceptRequest(webView.settings, true)
                true
            }
        }.onFailure { error ->
            Log.w("GadgetBypass", "cookie interception setup failed: ${error.javaClass.simpleName}")
        }.getOrDefault(false)

        if (gameResourceCacheMode != GameResourceCacheMode.NONE) {
            Log.i("GadgetBypass", "resource cache wrapper mode=${gameResourceCacheMode.wireName} cookieHeaders=$cookieInterceptSupported")
        }

        Log.d("GadgetBypass", "wrapping WebViewClient")
        webView.setWebViewClient(
            GadgetBypassWebViewClient(
                original = originalClient,
                engine = manager.engine,
                isEnabled = { manager.enabled && !kanxyHttpProxyConfigured },
                endpoint = { manager.endpoint },
                gameResourceEngine = gameResourceCacheEngine,
                cookiesIncludedInRequestHeaders = cookieInterceptSupported,
                modResourceInterceptor = { url, method, headers -> gameModManager?.intercept(url, method, headers) },
                useFreshGameResources = ::useFreshGameResources,
                ownsKanxyHttpImageCache = { view -> view === kanxyHttpImageCacheWebView },
                needsKanxyScriptFallback = { view -> kanxyWebSocketObserver?.needsScriptFallback(view) == true },
                isKanxyDiagnosticsEnabled = { kanxyDiagnosticChannel?.recording == true },
                onKanxyMainScript = { status -> kanxyDiagnosticChannel?.record(status) },
                fallbackCookieLookup = cookieManager::getCookie,
                ownerToken = gadgetBypassClientOwner,
                onDocumentStarted = { view ->
                    if (view !== nativeGameWebViewHost?.currentWebView) {
                        if (view === kanxyHttpImageCacheWebView) resetKanxyHttpImageCache()
                        kanxyWebSocketObserver?.onPageStarted(view)
                    }
                    if (view === boundWebView) {
                        fixedCanvasScaleApplier.cancel()
                        fixedCanvasScalePolicy.reset()
                    }
                },
            ).apply { startupActivityTracker = GameStartupActivityTracker(gameStartupActivitySetting) },
        )
    }

    private fun onGameResourceCacheModeChanged(mode: GameResourceCacheMode) {
        gameResourceCacheMode = mode
        if (mode != GameResourceCacheMode.NONE) {
            installGadgetBypassLayoutListener()
            ensureGadgetBypassWrap()
        } else if (gadgetBypassManager?.enabled != true && gameModManager == null) {
            restoreGadgetBypassClient()
            removeGadgetBypassLayoutListener()
        }
    }

    private fun restoreGadgetBypassClient() {
        if (!WebViewFeature.isFeatureSupported(WebViewFeature.GET_WEB_VIEW_CLIENT)) return
        val webViews = mutableListOf<WebView>()
        collectWebViews(window.decorView, webViews)
        for (webView in webViews) {
            val current = WebViewCompat.getWebViewClient(webView)
            if (current is GadgetBypassWebViewClient) {
                Log.d("GadgetBypass", "restoring original WebViewClient")
                webView.setWebViewClient(current.originalClient)
            }
        }
    }

    private fun installGadgetBypassLayoutListener() {
        if (gadgetBypassLayoutListener != null) return
        val listener = ViewTreeObserver.OnGlobalLayoutListener {
            ensureGadgetBypassWrap()
        }
        window.decorView.viewTreeObserver.addOnGlobalLayoutListener(listener)
        gadgetBypassLayoutListener = listener
    }

    private fun removeGadgetBypassLayoutListener() {
        gadgetBypassLayoutListener?.let { listener ->
            window.decorView.viewTreeObserver.removeOnGlobalLayoutListener(listener)
        }
        gadgetBypassLayoutListener = null
    }

    private fun setGameWebViewMuted(
        muted: Boolean,
        result: MethodChannel.Result,
    ) {
        // Keep the request even if the view is temporarily absent. Its next
        // attached owner will receive this target before game navigation.
        gameWebViewAudioState.setTarget(muted)
        val webViews = gameAudioWebViews()
        when (webViews.size) {
            0 -> result.error(
                "webview_not_found",
                "The game WebView is not attached yet.",
                null,
            )
            1 -> {
                try {
                    if (WebViewFeature.isFeatureSupported(WebViewFeature.MUTE_AUDIO)) {
                        gameWebViewAudioState.reconcile(webViews.single(), force = true) { view, desired ->
                            WebViewCompat.setAudioMuted(view, desired)
                        }
                        result.success(null)
                    } else {
                        result.error(
                            "mute_audio_unsupported",
                            "This Android WebView does not support per-WebView audio muting.",
                            null,
                        )
                    }
                } catch (error: RuntimeException) {
                    result.error(
                        "mute_audio_failed",
                        error.message ?: "Unable to change WebView audio state.",
                        null,
                    )
                }
            }
            else -> result.error(
                "multiple_webviews",
                "Expected one game WebView but found ${webViews.size}.",
                null,
            )
        }
    }

    private fun gameAudioWebViews(): List<WebView> {
        // A native game host is authoritative even while another PlatformView
        // is retiring. The legacy path still rejects ambiguous view trees.
        nativeGameWebViewHost?.currentWebView
            ?.takeIf { it.isAttachedToWindow }
            ?.let { return listOf(it) }
        return mutableListOf<WebView>().also { collectWebViews(window.decorView, it) }
    }

    private fun startupActivityWebView(nativeActivity: Boolean): WebView? {
        val native = nativeGameWebViewHost?.currentWebView
        if (nativeActivity) return native?.takeIf { it.isAttachedToWindow }
        val webViews = mutableListOf<WebView>()
        collectWebViews(window.decorView, webViews)
        return webViews.singleOrNull { it !== native && it.isAttachedToWindow }
    }

    private fun startupActivityTracker(webView: WebView): GameStartupActivityTracker? {
        if (!WebViewFeature.isFeatureSupported(WebViewFeature.GET_WEB_VIEW_CLIENT)) return null
        return (WebViewCompat.getWebViewClient(webView) as? GadgetBypassWebViewClient)
            ?.takeIf { it.ownerToken === gadgetBypassClientOwner }
            ?.startupActivityTracker
    }

    private fun isKanxyVpnActive(): Boolean = kanxyVpnMonitor?.active == true

    private fun isKanxyResourceRouteActive(): Boolean = kanxyResourceRoute != null

    private fun useFreshGameResources(): Boolean =
        isKanxyResourceRouteActive() || kanxyHttpProxyConfigured

    private fun kanxyRouteDiagnostic(): KanxyDiagnosticStatus {
        val route = kanxyResourceRoute ?: return KanxyDiagnosticStatus.ROUTE_INACTIVE
        return if (route.proxy == null) KanxyDiagnosticStatus.ROUTE_VPN else KanxyDiagnosticStatus.ROUTE_HTTP
    }

    private fun updateKanxyResourceRoute(refreshVpn: Boolean = false): Boolean {
        val vpnActive = isKanxyVpnActive()
        val proxy = if (vpnActive) null else webViewProxyManager?.currentNativeProxy()
        val httpActive = proxy != null && proxy == verifiedKanxyHttpProxy
        val previous = kanxyResourceRoute
        val route = when {
            !vpnActive && !httpActive -> null
            previous != null && previous.proxy == proxy && !refreshVpn -> previous
            else -> KanxyResourceRoute(proxy)
        }
        val changed = previous !== route
        if (changed) {
            kanxyHttpImageCache = null
            kanxyResourceRoute = route
            resourceRouteGeneration++
        }
        // A loopback proxy may already serve modified bytes while identity is being checked.
        shipPortraitChannel?.onRouteChanged(useFreshGameResources(), proxy, refresh = changed)
        if (changed) {
            kanxyDiagnosticChannel?.record(kanxyRouteDiagnostic())
            Log.i("YahagiKanxy", "Kanxy resource route active=${route != null} http=$httpActive")
            configureKanxyWebView(resetHttpImageCache = true)
            if (!vpnActive && (httpActive || previous?.proxy != null)) {
                publishKanxyGameRoute(kanxyGameRoute.observeHttp(httpActive), http = true)
            }
        }
        return changed
    }

    private fun reconcileKanxyGameRoute(allowRetry: Boolean = true) {
        val proxy = webViewProxyManager ?: return
        val state = kanxyGameRoute
        val route = state.beginReconcile() ?: return
        proxy.setKanxyVpnActive(route.active) { success ->
            if (kanxyGameRoute !== state) return@setKanxyVpnActive
            val change = state.finishReconcile(route, success)
            if (!success && allowRetry) {
                // AndroidX can finish a proxy update after the first wait timed out.
                NATIVE_WEB_VIEW_MAIN_HANDLER.postDelayed({
                    if (kanxyGameRoute === state) reconcileKanxyGameRoute(allowRetry = false)
                }, 500L)
            }
            if (change != null) publishKanxyGameRoute(change)
        }
    }

    private fun publishKanxyGameRoute(change: KanxyGameRouteState.Change, http: Boolean = false) {
        val route = change.route
        if ((latestKanxyGameRoute?.first ?: 0) >= route.generation) return
        Log.i("YahagiKanxy", "Game route ready active=${route.active} http=$http renewed=${change.renewed} generation=${route.generation}")
        val arguments = mapOf(
            "active" to route.active,
            "previous" to change.previous,
            "generation" to route.generation,
            "readyAt" to System.currentTimeMillis(),
            "http" to http,
            "renewed" to change.renewed,
        )
        latestKanxyGameRoute = route.generation to arguments
        if (route.active) kanxyWebSocketObserver?.reconnect(route.generation)
        gameFrameReloadChannel?.invokeMethod("kanxyRouteChanged", arguments)
    }

    private fun configureKanxyWebView(resetHttpImageCache: Boolean = false) {
        val webView = gameAudioWebViews().singleOrNull()
        kanxyWebViewCache.update(webView.takeIf { useFreshGameResources() }, kanxyResourceRoute)
        val cacheView = webView?.takeIf { kanxyResourceRoute?.proxy != null && it.isAttachedToWindow }
        if (setKanxyHttpImageCacheWebView(cacheView) || resetHttpImageCache) {
            resetKanxyHttpImageCache()
        }
        kanxyWebSocketObserver?.ensureInstalled(webView)
    }

    private fun setKanxyHttpImageCacheWebView(view: WebView?): Boolean {
        if (view === kanxyHttpImageCacheWebView) return false
        kanxyHttpImageCache = null
        kanxyHttpImageCacheWebView?.removeOnAttachStateChangeListener(kanxyHttpImageCacheDetachListener)
        kanxyHttpImageCacheWebView = view
        view?.addOnAttachStateChangeListener(kanxyHttpImageCacheDetachListener)
        return true
    }

    private fun resetKanxyHttpImageCache() {
        kanxyHttpImageCache = if (kanxyCacheClearOperation == null &&
            gameSurfacesResumed && kanxyHttpImageCacheWebView != null
        ) {
            currentVerifiedKanxyHttpProxy()?.let { KanxyHttpImageCache(it) }
        } else null
    }

    private fun clearKanxyCacheAndReload(
        disk: KanxyDiskResourceCache,
        bridge: AndroidGameFrameReloadBridge,
        result: MethodChannel.Result,
    ) {
        if (kanxyCacheClearOperation != null) {
            result.success("blocked")
            return
        }
        val operation = Any()
        kanxyCacheClearOperation = operation
        // Retire the old session before clearing files. Requests from the page
        // being replaced can still load, but cannot refill the cleared cache.
        kanxyHttpImageCache = null
        val view = gameAudioWebViews().singleOrNull()
        val route = resourceRouteGeneration
        CoroutineScope(Dispatchers.Main.immediate).launch {
            val cleared = withContext(Dispatchers.IO) { runCatching { disk.clear() } }
            fun release() {
                if (kanxyCacheClearOperation === operation) {
                    kanxyCacheClearOperation = null
                    resetKanxyHttpImageCache()
                }
            }
            if (cleared.isFailure) {
                release()
                result.error("kanxy_cache_clear_failed", "Could not clear Kanxy resource cache", null)
                return@launch
            }
            if (kanxyCacheClearOperation !== operation) {
                result.success("cleared")
                return@launch
            }
            bridge.reloadWhen(
                canDispatch = {
                    kanxyCacheClearOperation === operation && view != null &&
                        resourceRouteGeneration == route && gameSurfacesResumed && !isFinishing &&
                        !isDestroyed && gameAudioWebViews().singleOrNull() === view
                },
                beforeDispatch = { view?.clearCache(false) },
            ) { status, _ ->
                release()
                Log.i("YahagiKanxy", "Kanxy cache cleared; refresh=$status")
                result.success(if (status == "reloaded") "reloaded" else "cleared")
            }
        }
    }

    private fun currentVerifiedKanxyHttpProxy(): Proxy? = kanxyResourceRoute?.proxy?.takeIf {
        !isKanxyVpnActive() && it == webViewProxyManager?.currentNativeProxy()
    }

    // WebView interception runs off the main thread. The nullable cache records
    // its owner and foreground state without reading the Android view there.
    private fun currentKanxyHttpImageCache(): KanxyHttpImageCache? =
        kanxyHttpImageCache?.takeIf { it.proxy == currentVerifiedKanxyHttpProxy() }

    private fun disposeKanxyIntegration() {
        kanxyCacheClearOperation = null
        setKanxyHttpImageCacheWebView(null)
        kanxyDiagnosticChannel?.setRecording(false)
        kanxyDiagnosticChannel = null
        val httpMonitor = kanxyHttpProxyMonitor
        kanxyHttpProxyMonitor = null
        httpMonitor?.stop()
        verifiedKanxyHttpProxy = null
        kanxyHttpProxyConfigured = false
        kanxyResourceRoute = null
        resourceRouteGeneration++
        publishedResourceProxy = null
        kanxyVpnMonitor?.stop()
        kanxyVpnMonitor = null
        kanxyGameRoute = KanxyGameRouteState()
        latestKanxyGameRoute = null
        shipPortraitChannel?.dispose()
        shipPortraitChannel = null
        kanxyWebViewCache.update(null, null)
        kanxyWebSocketObserver?.detach()
        kanxyWebSocketObserver = null
    }

    private fun restoreGameWebViewAudio(force: Boolean = false) {
        if (!gameWebViewAudioState.hasTarget) return
        runCatching {
            val webView = gameAudioWebViews().singleOrNull() ?: return@runCatching
            if (!WebViewFeature.isFeatureSupported(WebViewFeature.MUTE_AUDIO)) return@runCatching
            gameWebViewAudioState.reconcile(webView, force) { view, desired ->
                WebViewCompat.setAudioMuted(view, desired)
            }
        }.onFailure { error ->
            Log.w("YahagiAudio", "Unable to restore the requested game audio state", error)
        }
    }

    private fun captureGameWebView(
        result: MethodChannel.Result,
        output: ScreenshotOutput = ScreenshotOutput.GALLERY,
    ) {
        if (
            output.requiresStoragePermission &&
            Build.VERSION.SDK_INT <= Build.VERSION_CODES.P &&
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.WRITE_EXTERNAL_STORAGE,
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            if (pendingScreenshotResult != null) {
                result.error("screenshot_busy", "A screenshot is already pending.", null)
                return
            }
            pendingScreenshotResult = result
            if (compositionImageHandler?.isAwaitingStoragePermission != true) {
                ActivityCompat.requestPermissions(
                    this,
                    arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE),
                    SCREENSHOT_PERMISSION_REQUEST,
                )
            }
            return
        }

        if (activeScreenshotResult != null) {
            result.error("screenshot_busy", "A screenshot is already in progress.", null)
            return
        }

        val webViews = mutableListOf<WebView>()
        collectWebViews(window.decorView, webViews)
        val candidates = webViews.mapIndexed { index, webView ->
            val location = IntArray(2)
            webView.getLocationInWindow(location)
            ScreenshotViewCandidate(
                index = index,
                visible = webView.visibility == View.VISIBLE && webView.isShown,
                attached = webView.isAttachedToWindow,
                width = webView.width,
                height = webView.height,
                windowX = location[0],
                windowY = location[1],
            )
        }
        val selected = ScreenshotCapturePolicy.select(candidates)
        if (selected == null) {
            result.error(
                "webview_not_found",
                "No visible game WebView with a valid size was found.",
                null,
            )
            return
        }
        val webView = webViews[selected.index]
        activeScreenshotResult = result
        activeScreenshotOutput = output

        try {
            captureScreenshotAttempt(
                webView = webView,
                selected = selected,
                attempts = ScreenshotCapturePolicy.captureAttempts(
                    supportsPixelCopy = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O,
                ),
                attemptIndex = 0,
                result = result,
            )
        } catch (error: Exception) {
            completeScreenshotError(
                result,
                "screenshot_failed",
                error.message ?: "Unable to capture the game WebView.",
            )
        }
    }

    private fun captureScreenshotAttempt(
        webView: WebView,
        selected: ScreenshotViewCandidate,
        attempts: List<ScreenshotCaptureAttempt>,
        attemptIndex: Int,
        result: MethodChannel.Result,
    ) {
        if (activeScreenshotResult !== result) return
        if (attemptIndex >= attempts.size) {
            completeScreenshotError(
                result,
                "blank_screenshot",
                "All WebView capture methods returned a blank or single-color image.",
            )
            return
        }

        when (attempts[attemptIndex]) {
            ScreenshotCaptureAttempt.PIXEL_COPY_RECT -> captureRectWithPixelCopy(
                webView,
                selected,
                attempts,
                attemptIndex,
                result,
            )
            ScreenshotCaptureAttempt.PIXEL_COPY_WINDOW -> captureWindowWithPixelCopy(
                webView,
                selected,
                attempts,
                attemptIndex,
                result,
            )
            ScreenshotCaptureAttempt.WEB_VIEW_DRAW -> captureWithWebViewDraw(
                webView,
                selected,
                attempts,
                attemptIndex,
                result,
            )
        }
    }

    private fun captureRectWithPixelCopy(
        webView: WebView,
        selected: ScreenshotViewCandidate,
        attempts: List<ScreenshotCaptureAttempt>,
        attemptIndex: Int,
        result: MethodChannel.Result,
    ) {
        val bitmap = Bitmap.createBitmap(
            selected.width,
            selected.height,
            Bitmap.Config.ARGB_8888,
        )
        val source = ScreenshotCapturePolicy.captureRect(selected)
        val sourceRect = Rect(source.left, source.top, source.right, source.bottom)
        requestPixelCopy(bitmap, sourceRect) { succeeded ->
            handleScreenshotAttempt(
                bitmap,
                succeeded,
                webView,
                selected,
                attempts,
                attemptIndex,
                result,
            )
        }
    }

    private fun captureWindowWithPixelCopy(
        webView: WebView,
        selected: ScreenshotViewCandidate,
        attempts: List<ScreenshotCaptureAttempt>,
        attemptIndex: Int,
        result: MethodChannel.Result,
    ) {
        val decorView = window.decorView
        if (decorView.width <= 0 || decorView.height <= 0) {
            scheduleNextScreenshotAttempt(
                webView, selected, attempts, attemptIndex, result,
            )
            return
        }
        val windowBitmap = Bitmap.createBitmap(
            decorView.width,
            decorView.height,
            Bitmap.Config.ARGB_8888,
        )
        requestPixelCopy(windowBitmap, null) { succeeded ->
            if (!succeeded || activeScreenshotResult !== result) {
                windowBitmap.recycle()
                if (activeScreenshotResult === result) {
                    scheduleNextScreenshotAttempt(
                        webView, selected, attempts, attemptIndex, result,
                    )
                }
                return@requestPixelCopy
            }
            val cropped = Bitmap.createBitmap(
                selected.width,
                selected.height,
                Bitmap.Config.ARGB_8888,
            )
            Canvas(cropped).drawBitmap(
                windowBitmap,
                -selected.windowX.toFloat(),
                -selected.windowY.toFloat(),
                null,
            )
            windowBitmap.recycle()
            handleScreenshotAttempt(
                cropped,
                true,
                webView,
                selected,
                attempts,
                attemptIndex,
                result,
            )
        }
    }

    private fun requestPixelCopy(
        bitmap: Bitmap,
        sourceRect: Rect?,
        onComplete: (Boolean) -> Unit,
    ) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            onComplete(false)
            return
        }
        try {
            val listener = PixelCopy.OnPixelCopyFinishedListener { copyResult ->
                onComplete(copyResult == PixelCopy.SUCCESS)
            }
            if (sourceRect == null) {
                PixelCopy.request(window, bitmap, listener, Handler(Looper.getMainLooper()))
            } else {
                PixelCopy.request(
                    window,
                    sourceRect,
                    bitmap,
                    listener,
                    Handler(Looper.getMainLooper()),
                )
            }
        } catch (_: Exception) {
            onComplete(false)
        }
    }

    private fun captureWithWebViewDraw(
        webView: WebView,
        selected: ScreenshotViewCandidate,
        attempts: List<ScreenshotCaptureAttempt>,
        attemptIndex: Int,
        result: MethodChannel.Result,
    ) {
        webView.postOnAnimation {
            if (activeScreenshotResult !== result) return@postOnAnimation
            val bitmap = Bitmap.createBitmap(
                selected.width,
                selected.height,
                Bitmap.Config.ARGB_8888,
            )
            try {
                webView.draw(Canvas(bitmap))
                handleScreenshotAttempt(
                    bitmap,
                    true,
                    webView,
                    selected,
                    attempts,
                    attemptIndex,
                    result,
                )
            } catch (_: Exception) {
                bitmap.recycle()
                scheduleNextScreenshotAttempt(
                    webView, selected, attempts, attemptIndex, result,
                )
            }
        }
    }

    private fun handleScreenshotAttempt(
        bitmap: Bitmap,
        succeeded: Boolean,
        webView: WebView,
        selected: ScreenshotViewCandidate,
        attempts: List<ScreenshotCaptureAttempt>,
        attemptIndex: Int,
        result: MethodChannel.Result,
    ) {
        if (activeScreenshotResult !== result) {
            bitmap.recycle()
            return
        }
        if (succeeded && hasVisualContent(bitmap)) {
            finishScreenshot(bitmap, result)
            return
        }
        bitmap.recycle()
        scheduleNextScreenshotAttempt(webView, selected, attempts, attemptIndex, result)
    }

    private fun scheduleNextScreenshotAttempt(
        webView: WebView,
        selected: ScreenshotViewCandidate,
        attempts: List<ScreenshotCaptureAttempt>,
        attemptIndex: Int,
        result: MethodChannel.Result,
    ) {
        webView.postOnAnimation {
            captureScreenshotAttempt(
                webView,
                selected,
                attempts,
                attemptIndex + 1,
                result,
            )
        }
    }

    private fun finishScreenshot(bitmap: Bitmap, result: MethodChannel.Result) {
        if (activeScreenshotResult !== result) {
            bitmap.recycle()
            return
        }
        val output = activeScreenshotOutput
        screenshotExportWorker.submit(
            work = { cancelled ->
                if (output == ScreenshotOutput.MEMORY_PREVIEW) {
                    val bytes = ByteArrayOutputStream().use { stream ->
                        check(bitmap.compress(Bitmap.CompressFormat.PNG, 100, stream)) {
                            "Unable to encode the game preview."
                        }
                        stream.toByteArray()
                    }
                    ScreenshotExport(bytes)
                } else {
                    val timestamp = SimpleDateFormat("yyyyMMdd-HHmmss-SSS", Locale.US)
                        .format(Date())
                    saveScreenshotToGallery(bitmap, ScreenshotDestination.create(timestamp), cancelled)
                }
            },
            release = bitmap::recycle,
        ) { exported ->
            if (activeScreenshotResult !== result) {
                false
            } else {
                exported.fold(
                    onSuccess = {
                        activeScreenshotResult = null
                        activeScreenshotOutput = null
                        result.success(it.value)
                    },
                    onFailure = {
                        completeScreenshotError(result, "screenshot_failed",
                            it.message ?: "Unable to save the game screenshot.")
                    },
                )
                true
            }
        }
    }

    private fun completeScreenshotError(
        result: MethodChannel.Result,
        code: String,
        message: String,
    ) {
        if (activeScreenshotResult !== result) return
        activeScreenshotResult = null
        activeScreenshotOutput = null
        result.error(code, message, null)
    }

    private fun saveScreenshotToGallery(
        bitmap: Bitmap,
        destination: ScreenshotDestination,
        cancelled: () -> Boolean,
    ): ScreenshotExport {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return saveScreenshotWithMediaStore(bitmap, destination, cancelled)
        }

        @Suppress("DEPRECATION")
        val picturesRoot = Environment.getExternalStoragePublicDirectory(
            Environment.DIRECTORY_PICTURES,
        )
        val outputDirectory = File(picturesRoot, "Yahagi")
        if (!outputDirectory.exists() && !outputDirectory.mkdirs()) {
            throw IllegalStateException("Unable to create the gallery directory.")
        }
        val output = File(outputDirectory, destination.fileName)
        val scanCleanup = ScreenshotScanCleanup<Uri> { uri ->
            contentResolver.delete(uri, null, null)
        }
        return writeLegacyScreenshotExport(output, destination.displayLocation, scanCleanup::discard) {
            FileOutputStream(output).use { stream ->
                check(bitmap.compress(Bitmap.CompressFormat.PNG, 100, stream)) {
                    "Unable to encode screenshot."
                }
            }
            check(!cancelled()) { "The screenshot request was cancelled." }
            MediaScannerConnection.scanFile(
                this, arrayOf(output.absolutePath), arrayOf("image/png"),
            ) { _, uri ->
                runCatching { scanCleanup.onScanned(uri) }
            }
        }
    }

    @RequiresApi(Build.VERSION_CODES.Q)
    private fun saveScreenshotWithMediaStore(
        bitmap: Bitmap,
        destination: ScreenshotDestination,
        cancelled: () -> Boolean,
    ): ScreenshotExport {
        val values = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, destination.fileName)
            put(MediaStore.Images.Media.MIME_TYPE, "image/png")
            put(MediaStore.Images.Media.RELATIVE_PATH, destination.relativeDirectory)
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }
        val collection = MediaStore.Images.Media.getContentUri(
            MediaStore.VOLUME_EXTERNAL_PRIMARY,
        )
        val uri = contentResolver.insert(collection, values)
            ?: throw IllegalStateException("Unable to create a gallery entry.")

        return writeScreenshotExport(destination.displayLocation, discard = {
            contentResolver.delete(uri, null, null)
        }) {
            contentResolver.openOutputStream(uri, "w").use { stream ->
                if (
                    stream == null ||
                    !bitmap.compress(Bitmap.CompressFormat.PNG, 100, stream)
                ) {
                    throw IllegalStateException("Unable to encode screenshot.")
                }
            }
            check(!cancelled()) { "The screenshot request was cancelled." }
            values.clear()
            values.put(MediaStore.Images.Media.IS_PENDING, 0)
            check(contentResolver.update(uri, values, null, null) > 0) {
                "Unable to publish the gallery entry."
            }
        }
    }

    private fun hasVisualContent(bitmap: Bitmap): Boolean {
        val stepX = (bitmap.width / 20).coerceAtLeast(1)
        val stepY = (bitmap.height / 20).coerceAtLeast(1)
        var firstColor: Int? = null
        var hasOpaquePixel = false
        var y = 0
        while (y < bitmap.height) {
            var x = 0
            while (x < bitmap.width) {
                val color = bitmap.getPixel(x, y)
                hasOpaquePixel = hasOpaquePixel || color ushr 24 != 0
                if (firstColor == null) {
                    firstColor = color
                } else if (color != firstColor && hasOpaquePixel) {
                    return true
                }
                x += stepX
            }
            y += stepY
        }
        return false
    }

    private fun setFixedCanvasScaling(
        contentWidth: Int,
        contentHeight: Int,
        result: MethodChannel.Result,
    ) {
        val webViews = mutableListOf<WebView>()
        collectWebViews(window.decorView, webViews)
        when (webViews.size) {
            0 -> result.error(
                "webview_not_found",
                "The game WebView is not attached yet.",
                null,
            )
            1 -> {
                try {
                    val webView = webViews.single()
                    fixedCanvasContentWidth = contentWidth
                    fixedCanvasContentHeight = contentHeight

                    if (boundWebView !== webView) {
                        fixedCanvasLayoutListener?.let { listener ->
                            boundWebView?.removeOnLayoutChangeListener(listener)
                        }
                        fixedCanvasScalePolicy.reset()
                        boundWebView = webView

                        val listener = View.OnLayoutChangeListener {
                                _, left, top, right, bottom, oldLeft, oldTop, oldRight, oldBottom ->
                            if (right - left != oldRight - oldLeft || bottom - top != oldBottom - oldTop) {
                                // Even a zero/sliver intermediate size invalidates
                                // the preceding stable-viewport wait.
                                fixedCanvasScaleApplier.cancel()
                                applyFixedCanvasScale(
                                    webView,
                                    right - left,
                                    bottom - top,
                                    force = true,
                                )
                            }
                        }
                        fixedCanvasLayoutListener = listener
                        webView.addOnLayoutChangeListener(listener)
                    }

                    webView.settings.useWideViewPort = true
                    webView.settings.loadWithOverviewMode = false
                    webView.settings.builtInZoomControls = true
                    webView.settings.displayZoomControls = false

                    // A new document resets WebView's effective initial scale even
                    // when the outer view keeps the same dimensions. Reapply after
                    // the current UI/layout work and only then complete the channel.
                    webView.post {
                        try {
                            applyFixedCanvasScale(
                                webView,
                                webView.width,
                                webView.height,
                                force = true,
                            ) { outcome ->
                                outcome.fold(
                                    onSuccess = { result.success(null) },
                                    onFailure = { error ->
                                        result.error(
                                            "scaling_failed",
                                            error.message ?: "Unable to set WebView scaling.",
                                            null,
                                        )
                                    },
                                )
                            }
                        } catch (error: RuntimeException) {
                            result.error(
                                "scaling_failed",
                                error.message ?: "Unable to set WebView scaling.",
                                null,
                            )
                        }
                    }
                } catch (error: RuntimeException) {
                    result.error(
                        "scaling_failed",
                        error.message ?: "Unable to set WebView scaling.",
                        null,
                    )
                }
            }
            else -> result.error(
                "multiple_webviews",
                "Expected one game WebView but found ${webViews.size}.",
                null,
            )
        }
    }

    private fun applyFixedCanvasScale(
        webView: WebView,
        viewportWidth: Int,
        viewportHeight: Int,
        force: Boolean = false,
        onComplete: (Result<Boolean>) -> Unit = { outcome ->
            outcome.exceptionOrNull()?.let { error ->
                Log.d("NativeGamePresentation", "Unable to set WebView scaling.", error)
            }
        },
    ) {
        val scalePercent = fixedCanvasScalePolicy.nextScalePercent(
            viewportWidth,
            viewportHeight,
            fixedCanvasContentWidth,
            fixedCanvasContentHeight,
            force,
            imeVisible = ViewCompat.getRootWindowInsets(webView)
                ?.isVisible(WindowInsetsCompat.Type.ime()) == true,
        ) ?: run {
            onComplete(Result.success(false))
            return
        }
        fixedCanvasScaleApplier.apply(
            webView,
            viewportWidth,
            scalePercent,
            fixedCanvasContentWidth,
            fixedCanvasContentHeight,
            isCurrent = {
                !isFinishing && !isDestroyed && boundWebView === webView &&
                    webView.isAttachedToWindow && webView.width == viewportWidth &&
                    webView.height == viewportHeight
            },
        ) { outcome ->
            val completed = try {
                if (outcome.getOrThrow()) {
                    shipSubtitleBridge?.refreshDisplayScale(minOf(
                        viewportWidth.toDouble() / fixedCanvasContentWidth,
                        viewportHeight.toDouble() / fixedCanvasContentHeight,
                    ))
                }
                outcome
            } catch (error: RuntimeException) {
                Result.failure<Boolean>(error)
            }
            onComplete(completed)
        }
    }

    private val nativePresentationMethodResult = object : MethodChannel.Result {
        override fun success(result: Any?) = Unit

        override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
            Log.d("NativeGamePresentation", "$errorCode: $errorMessage")
        }

        override fun notImplemented() {
            Log.d("NativeGamePresentation", "notImplemented")
        }
    }

    private fun applyNativeGamePresentation(hasGameSurface: Boolean) {
        if (isFinishing || isDestroyed) return
        if (Looper.myLooper() != Looper.getMainLooper()) {
            nativeWebViewHandler.post { applyNativeGamePresentation(hasGameSurface) }
            return
        }
        if (hasGameSurface) {
            setFixedCanvasScaling(
                fixedCanvasContentWidth,
                fixedCanvasContentHeight,
                nativePresentationMethodResult,
            )
        } else {
            releaseFixedCanvasScaling(nativePresentationMethodResult)
        }
    }

    private fun releaseFixedCanvasScaling(result: MethodChannel.Result) {
        try {
            fixedCanvasScaleApplier.cancel()
            val webView = boundWebView
            fixedCanvasLayoutListener?.let { listener ->
                webView?.removeOnLayoutChangeListener(listener)
            }
            fixedCanvasLayoutListener = null
            boundWebView = null
            fixedCanvasScalePolicy.reset()

            if (webView != null) {
                webView.settings.useWideViewPort = false
                webView.settings.loadWithOverviewMode = false
            }
            result.success(null)
        } catch (error: RuntimeException) {
            result.error(
                "scaling_release_failed",
                error.message ?: "Unable to release WebView scaling.",
                null,
            )
        }
    }

    private fun scheduleGameSurfaceRecovery(reason: GameSurfaceRecoveryReason) {
        if (isFinishing || isDestroyed) return
        if (!gameSurfacesResumed) {
            deferredGameSurfaceRecoveryReason = reason
            return
        }

        Log.d("GameSurfaceRecovery", "Scheduling recovery for $reason")
        pendingGameSurfaceRecoveryActions.forEach(
            gameSurfaceRecoveryHandler::removeCallbacks,
        )
        pendingGameSurfaceRecoveryActions.clear()

        lateinit var action: Runnable
        action = Runnable {
            pendingGameSurfaceRecoveryActions.remove(action)
            if (gameSurfacesResumed && !isFinishing && !isDestroyed) {
                recoverGameSurfaces()
            }
        }
        pendingGameSurfaceRecoveryActions.add(action)
        gameSurfaceRecoveryHandler.postDelayed(action, 200L)
    }

    private fun recoverGameSurfaces() {
        val decorView = window.decorView
        decorView.requestApplyInsets()

        val webViews = mutableListOf<WebView>()
        collectWebViews(decorView, webViews)
        val webView = boundWebView?.takeIf {
            it.isAttachedToWindow && it.width > 0 && it.height > 0
        } ?: webViews.singleOrNull()?.takeIf {
            it.isAttachedToWindow && it.width > 0 && it.height > 0
        }
            ?: return

        webView.requestLayout()
        webView.invalidate()
        webView.postInvalidateOnAnimation()
        applyFixedCanvasScale(
            webView,
            webView.width,
            webView.height,
            force = true,
        )
        webView.evaluateJavascript(
            """
            (() => {
              window.dispatchEvent(new Event('resize'));
              const gameFrame = document.getElementById('game_frame');
              try {
                gameFrame?.contentWindow?.dispatchEvent(new Event('resize'));
              } catch (_) {}
            })();
            """.trimIndent(),
            null,
        )
    }

    private fun collectWebViews(
        view: View,
        results: MutableList<WebView>,
    ) {
        if (view is WebView) {
            results.add(view)
        }
        if (view is ViewGroup) {
            for (index in 0 until view.childCount) {
                collectWebViews(view.getChildAt(index), results)
            }
        }
    }
}
