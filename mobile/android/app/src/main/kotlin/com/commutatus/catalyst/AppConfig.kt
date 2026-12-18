package com.commutatus.catalyst

import android.content.Context
import android.webkit.CookieManager
import androidx.core.content.edit

/**
 * Server settings. The base URL comes from the `catalystBaseUrl` Gradle property. Debug builds can change it
 * at runtime by launching with an extra: `adb shell am start -n com.commutatus.catalyst/.LaunchActivity -e baseUrl http://...`
 * Release builds only use the built-in URL, as any app on the device can launch LaunchActivity with extras.
 */
object AppConfig {
    private const val PREFS = "catalyst"
    private const val KEY_BASE_URL = "base_url"

    fun baseUrl(context: Context): String =
        savedBaseUrl(context)?.takeIf { BuildConfig.DEBUG } ?: BuildConfig.CATALYST_BASE_URL

    fun setBaseUrl(context: Context, url: String) {
        if (BuildConfig.DEBUG) prefs(context).edit { putString(KEY_BASE_URL, url.trimEnd('/')) }
    }

    /**
     * Release builds used to save the URL too. Without the tabs from that server, MainActivity starts over
     * from LaunchActivity instead of restoring its pages.
     */
    fun discardSavedBaseUrl(context: Context) {
        if (BuildConfig.DEBUG || savedBaseUrl(context) == null) return
        RemoteTabs.clear(context)
        prefs(context).edit { remove(KEY_BASE_URL) }
    }

    val mountPath: String get() = BuildConfig.CATALYST_MOUNT_PATH

    /** Catalyst's Hotwire Native path configuration endpoint for Android. */
    fun pathConfigurationUrl(context: Context) = url(context, "$mountPath/hotwire_native/android")

    /**
     * The web view's cookies for the server. Catalyst only lists tabs for a signed-in user, and the
     * session lives in the web view, so native requests for the path configuration send these along.
     */
    fun requestHeaders(context: Context): Map<String, String> =
        CookieManager.getInstance().getCookie(baseUrl(context))?.let { mapOf("Cookie" to it) }.orEmpty()

    fun url(context: Context, path: String) = baseUrl(context).trimEnd('/') + path

    private fun savedBaseUrl(context: Context) = prefs(context).getString(KEY_BASE_URL, null)

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
}
