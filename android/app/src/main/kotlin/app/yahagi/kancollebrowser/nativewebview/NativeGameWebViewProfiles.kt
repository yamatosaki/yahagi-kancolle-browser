package app.yahagi.kancollebrowser.nativewebview

import android.annotation.SuppressLint
import android.webkit.CookieManager
import android.webkit.WebStorage
import android.webkit.WebView
import androidx.webkit.Profile
import androidx.webkit.ProfileStore
import androidx.webkit.WebStorageCompat
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature

internal interface NativeGameWebViewProfiles {
    fun isSupported(): Boolean

    fun clear(profileName: String?, onComplete: (Exception?) -> Unit)
}

internal object AndroidNativeGameWebViewProfiles : NativeGameWebViewProfiles {
    override fun isSupported(): Boolean =
        WebViewFeature.isFeatureSupported(WebViewFeature.MULTI_PROFILE) &&
            WebViewFeature.isFeatureSupported(WebViewFeature.DELETE_BROWSING_DATA)

    @SuppressLint("RequiresFeature")
    fun select(webView: WebView, profileName: String) {
        check(isSupported()) { "Isolated game login profiles are unavailable." }
        WebViewCompat.setProfile(webView, profileName)
    }

    fun cookiesFor(webView: WebView): CookieManager =
        if (WebViewFeature.isFeatureSupported(WebViewFeature.MULTI_PROFILE)) {
            WebViewCompat.getProfile(webView).cookieManager
        } else {
            CookieManager.getInstance()
        }

    @SuppressLint("RequiresFeature")
    override fun clear(profileName: String?, onComplete: (Exception?) -> Unit) {
        check(isSupported()) { "Isolated game login profiles are unavailable." }
        val storage = if (profileName == null) {
            WebStorage.getInstance()
        } else {
            ProfileStore.getInstance().getProfile(profileName)?.webStorage
        }
        if (storage == null) {
            // A previously removed or never-created profile has no website data to clear.
            onComplete(null)
            return
        }
        WebStorageCompat.deleteBrowsingData(storage) { onComplete(null) }
    }
}

private val gameProfileNamePattern = Regex("[A-Za-z0-9_-]{1,100}")

internal fun isValidGameProfileName(name: String): Boolean =
    !name.equals(Profile.DEFAULT_PROFILE_NAME, ignoreCase = true) && gameProfileNamePattern.matches(name)
