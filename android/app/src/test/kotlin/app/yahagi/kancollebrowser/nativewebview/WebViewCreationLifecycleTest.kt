package app.yahagi.kancollebrowser.nativewebview

import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class WebViewCreationLifecycleTest {
    private val mode = NativeWebViewActivityStartupCoordinator.NATIVE_ACTIVITY_RENDERING_MODE
    private class MemoryStore(var state: NativeWebViewStartupSnapshot) : NativeWebViewStartupStore {
        override fun read() = NativeWebViewStartupReadResult.Success(state)
        override fun write(nextSnapshot: NativeWebViewStartupSnapshot): NativeWebViewStartupWriteResult {
            state = nextSnapshot
            return NativeWebViewStartupWriteResult.Durable
        }
    }

    private class ThrowingHost : NativeGameWebViewHostOperations {
        override val currentGeneration: Long? = null
        override val currentProfileName: String? = null
        override fun create(profileName: String?): Long? {
            throw NativeGameWebViewCreateException(
                NativeGameWebViewCreateStage.CONFIGURE_WEB_VIEW,
                IllegalStateException("synthetic"), "test.provider", "test", 35,
            )
        }
        override fun setBounds(generation: Long, bounds: NativeGameWebViewBounds): Nothing = error("unexpected bounds")
        override fun setVisible(generation: Long, visible: Boolean): Nothing = error("unexpected visibility")
        override fun setStartupCard(generation: Long, card: NativeGameStartupCardData?): Nothing = error("unexpected card")
        override fun loadUri(uri: String): Nothing = error("unexpected load")
        override fun showLocalHome(html: String): Nothing = error("unexpected local home")
        override fun reload(): Nothing = error("unexpected reload")
        override fun canGoBack(): Nothing = error("unexpected navigation")
        override fun goBack(): Nothing = error("unexpected navigation")
        override fun runJavaScript(javascript: String): Nothing = error("unexpected script")
        override fun fitGameScreen(javascript: String): Nothing = error("unexpected fit")
        override fun clearCache(): Nothing = error("unexpected clear")
        override fun clearSession(onComplete: (Exception?) -> Unit): Nothing = error("unexpected clear session")
        override fun destroy(generation: Long): Nothing = error("no host to destroy")
    }

    private class Reply : MethodChannel.Result {
        val codes = mutableListOf<String>()
        var details: Any? = null
        override fun success(result: Any?): Nothing = throw AssertionError("unexpected success")
        override fun notImplemented(): Nothing = throw AssertionError("unexpected method")
        override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
            codes += errorCode
            details = errorDetails
        }
    }

    private fun failCreate(observer: NativeGameWebViewLifecycleObserver) {
        val channel = NativeGameWebViewChannel()
        val token = channel.attachActivity({ it() }, observer)
        channel.attachHost(token, ThrowingHost())
        val result = Reply()
        channel.onMethodCall(MethodCall("create", mapOf("renderer" to "webgl")), result)
        assertEquals(listOf("native_webview_create_failed"), result.codes)
        assertEquals("configure_web_view", (result.details as Map<*, *>)["stage"])
        channel.detachActivity(token)
    }

    @Test
    fun `the first exception is recorded even if the activity closes before timeout`() {
        val store = MemoryStore(NativeWebViewStartupSnapshot(0, null, null, mode))
        var cancelled = 0
        val startup = NativeWebViewActivityStartupCoordinator(
            NativeWebViewStartupGuard(store, NativeWebViewProcessSessionId("synthetic")),
            { 100L }, { _, _ -> }, { cancelled++ }, { throw AssertionError("early fallback") },
        )
        assertEquals(NativeWebViewActivityStartupOutcome.StartHost, startup.begin(mode))
        failCreate(startup)
        assertEquals(1, cancelled)
        startup.close()
        assertEquals(1, store.state.consecutiveFailures)
        assertNull(store.state.attemptStartedAtMs)
        assertEquals(mode, store.state.storedRenderingMode)
    }

    @Test
    fun `the second startup failure falls back once and retired timers do not retrigger it`() {
        val store = MemoryStore(NativeWebViewStartupSnapshot(1, null, null, mode))
        var restarts = 0
        var timeout: (() -> Unit)? = null
        val startup = NativeWebViewActivityStartupCoordinator(
            NativeWebViewStartupGuard(store, NativeWebViewProcessSessionId("synthetic")),
            { 100L }, { _, callback -> timeout = callback }, {}, { restarts++ },
        )
        assertEquals(NativeWebViewActivityStartupOutcome.StartHost, startup.begin(mode))
        failCreate(startup)
        assertEquals("compatibility", store.state.storedRenderingMode)
        assertEquals(1, restarts)
        timeout?.invoke()
        assertEquals(1, restarts)
    }

    @Test
    fun `a replacement failure after page readiness does not count as a startup failure`() {
        val store = MemoryStore(NativeWebViewStartupSnapshot(0, null, null, mode))
        val startup = NativeWebViewActivityStartupCoordinator(
            NativeWebViewStartupGuard(store, NativeWebViewProcessSessionId("synthetic")),
            { 100L }, { _, _ -> }, {}, { throw AssertionError("unexpected fallback") },
        )
        assertEquals(NativeWebViewActivityStartupOutcome.StartHost, startup.begin(mode))
        startup.onPageFinished()
        failCreate(startup)
        assertEquals(NativeWebViewStartupSnapshot(0, null, null, mode), store.state)
    }

    @Test
    fun `the observer gets a single failure and cannot swallow the channel reply`() {
        var calls = 0
        failCreate(object : NativeGameWebViewLifecycleObserver {
            override fun onCreateFailed() {
                calls++
                throw IllegalStateException("synthetic observer failure")
            }
        })
        assertEquals(1, calls)
    }
}
