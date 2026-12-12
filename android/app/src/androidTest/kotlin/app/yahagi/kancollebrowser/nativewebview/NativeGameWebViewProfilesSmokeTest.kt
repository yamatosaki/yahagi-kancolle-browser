package app.yahagi.kancollebrowser.nativewebview

import android.webkit.CookieManager
import android.widget.FrameLayout
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import java.util.UUID
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicReference
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class NativeGameWebViewProfilesSmokeTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val profiles = AndroidNativeGameWebViewProfiles
    private val nonce = UUID.randomUUID().toString().replace("-", "")
    private val profileA = "yahagi_account_${nonce}_a"
    private val profileB = "yahagi_account_${nonce}_b"
    private val origin = "https://yahagi-profile-smoke-$nonce.invalid/"
    private lateinit var host: ActivityWebViewHost

    @Test
    fun namedProfilesSurviveViewReplacementAndClearOnlyTheRequestedProfile() {
        assumeTrue(
            "Android WebView must support MULTI_PROFILE and DELETE_BROWSING_DATA",
            onMain(profiles::isSupported),
        )
        val context = instrumentation.targetContext
        host = onMain { ActivityWebViewHost(context, FrameLayout(context), QuietEventSink) }

        withProfile(null) { cookies ->
            assertNull(cookie(cookies))
            setCookie(cookies, "default")
        }
        withProfile(profileA) { cookies ->
            assertNull(cookie(cookies))
            setCookie(cookies, "alpha")
        }
        withProfile(profileB) { cookies ->
            assertNull(cookie(cookies))
            setCookie(cookies, "beta")
        }
        withProfile(profileA) { cookies -> assertEquals("$COOKIE=alpha", cookie(cookies)) }

        // A's view has retired. Clearing its browsing data must preserve the
        // live B view and the existing default profile.
        withProfile(profileB) { cookies ->
            assertEquals("$COOKIE=beta", cookie(cookies))
            clearProfile(profileA)
            assertEquals("$COOKIE=beta", cookie(cookies))
        }
        withProfile(profileA) { cookies -> assertNull(cookie(cookies)) }
        withProfile(null) { cookies -> assertEquals("$COOKIE=default", cookie(cookies)) }
    }

    @After
    fun cleanUpSyntheticData() {
        if (!::host.isInitialized) return
        onMain { host.destroyCurrent() }
        try {
            clearProfile(profileA)
        } finally {
            try {
                clearProfile(profileB)
            } finally {
                // The real default profile may already contain player data.
                // Expire only the single test cookie at this unique origin.
                withProfile(null) { cookies -> setCookie(cookies, "", maxAge = 0) }
            }
        }
    }

    private fun withProfile(profileName: String?, action: (CookieManager) -> Unit) {
        val generation = onMain { checkNotNull(host.create(profileName)) }
        try {
            val cookies = onMain {
                assertEquals(profileName, host.currentProfileName)
                profiles.cookiesFor(checkNotNull(host.currentWebView))
            }
            action(cookies)
        } finally {
            onMain { assertTrue("The test WebView must retire", host.destroy(generation)) }
        }
    }

    private fun cookie(cookies: CookieManager): String? = onMain { cookies.getCookie(origin) }

    private fun setCookie(cookies: CookieManager, value: String, maxAge: Int = 300) {
        val completed = CountDownLatch(1)
        val accepted = AtomicReference<Boolean>()
        onMain {
            cookies.setCookie(origin, "$COOKIE=$value; Max-Age=$maxAge; Path=/; Secure; HttpOnly") {
                accepted.set(it)
                completed.countDown()
            }
        }
        assertTrue("WebView cookie operation timed out", completed.await(10, TimeUnit.SECONDS))
        assertEquals(true, accepted.get())
        onMain { cookies.flush() }
    }

    private fun clearProfile(profileName: String) {
        val completed = CountDownLatch(1)
        val failure = AtomicReference<Exception?>()
        onMain {
            profiles.clear(profileName) {
                failure.set(it)
                completed.countDown()
            }
        }
        assertTrue("WebView profile cleanup timed out", completed.await(10, TimeUnit.SECONDS))
        assertNull(failure.get())
    }

    private fun <T> onMain(action: () -> T): T {
        val result = AtomicReference<Result<T>>()
        instrumentation.runOnMainSync { result.set(runCatching(action)) }
        return checkNotNull(result.get()).getOrThrow()
    }

    private object QuietEventSink : NativeGameWebViewEventSink {
        override fun created(generation: Long) = Unit
        override fun pageStarted(generation: Long, url: String) = Unit
        override fun pageFinished(generation: Long, url: String) = Unit
        override fun mainFrameError(generation: Long, errorCode: Int, description: String) = Unit
        override fun navigationBlocked(generation: Long, scheme: String) = Unit
        override fun renderProcessGone(generation: Long, didCrash: Boolean) = Unit
        override fun destroyed(generation: Long) = Unit
    }

    private companion object {
        const val COOKIE = "yahagi_profile_smoke"
    }
}
