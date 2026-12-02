package com.commutatus.catalyst

import android.content.Context
import android.webkit.CookieManager
import androidx.core.content.edit

/**
 * Server settings. The base URL comes from the `catalystBaseUrl` Gradle property and can be changed
 * at runtime by launching with an extra: `adb shell am start -n com.commutatus.catalyst/.LaunchActivity -e baseUrl http://...`
 */
object AppConfig {
    private const val PREFS = "catalyst"
    private const val KEY_BASE_URL = "base_url"

    fun baseUrl(context: Context): String =
        prefs(context).getString(KEY_BASE_URL, null) ?: BuildConfig.CATALYST_BASE_URL

    fun setBaseUrl(context: Context, url: String) =
        prefs(context).edit { putString(KEY_BASE_URL, url.trimEnd('/')) }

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

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
}
