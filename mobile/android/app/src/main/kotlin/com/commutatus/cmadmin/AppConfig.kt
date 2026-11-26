package com.commutatus.cmadmin

import android.content.Context
import androidx.core.content.edit

/**
 * Server settings. The base URL comes from the `cmAdminBaseUrl` Gradle property and can be changed
 * at runtime by launching with an extra: `adb shell am start -n com.commutatus.cmadmin/.LaunchActivity -e baseUrl http://...`
 */
object AppConfig {
    private const val PREFS = "cm_admin"
    private const val KEY_BASE_URL = "base_url"

    fun baseUrl(context: Context): String =
        prefs(context).getString(KEY_BASE_URL, null) ?: BuildConfig.CM_ADMIN_BASE_URL

    fun setBaseUrl(context: Context, url: String) =
        prefs(context).edit { putString(KEY_BASE_URL, url.trimEnd('/')) }

    val mountPath: String get() = BuildConfig.CM_ADMIN_MOUNT_PATH

    /** cm-admin's Hotwire Native path configuration endpoint for Android. */
    fun pathConfigurationUrl(context: Context) = url(context, "$mountPath/hotwire_native/android")

    fun url(context: Context, path: String) = baseUrl(context).trimEnd('/') + path

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
}
