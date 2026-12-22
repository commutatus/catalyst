package com.commutatus.catalyst

import android.content.Context
import androidx.annotation.DrawableRes
import androidx.core.content.edit
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL

/** A `settings.tabs` entry from Catalyst's path configuration. */
data class RemoteTab(val title: String, val path: String, val icon: String?, val image: String? = null) {
    /**
     * The Font Awesome drawable the sync generated for `image`, else the bundled `ic_symbol_<name>` drawable for the
     * Material Symbols name in `icon`; unknown names fall back to `apps`.
     */
    @DrawableRes
    fun iconResId(context: Context): Int =
        listOfNotNull(image, "ic_symbol_" + (icon ?: "apps").replace(Regex("[^a-z0-9_]"), "_"))
            .map { context.resources.getIdentifier(it, "drawable", context.packageName) }
            .firstOrNull { it != 0 } ?: R.drawable.ic_symbol_apps
}

/**
 * Fetches the path configuration as the web view's signed-in user and keeps its tabs in SharedPreferences, so MainActivity can
 * rebuild the same tabs after the process is restored.
 */
object RemoteTabs {
    private const val PREFS = "catalyst_tabs"
    private const val KEY_JSON = "path_configuration"

    /** Blocking: call off the main thread. */
    fun fetch(context: Context): List<RemoteTab> {
        val connection = URL(AppConfig.pathConfigurationUrl(context)).openConnection() as HttpURLConnection
        connection.connectTimeout = 15_000
        connection.readTimeout = 15_000
        connection.useCaches = false
        // The request carries the session cookie, which a redirect would pass on to wherever it points.
        connection.instanceFollowRedirects = false
        AppConfig.requestHeaders(context).forEach { (name, value) -> connection.setRequestProperty(name, value) }
        try {
            val status = connection.responseCode
            if (status !in 200..299) error("HTTP $status")
            val json = connection.inputStream.bufferedReader().use { it.readText() }
            val tabs = parse(json)
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit { putString(KEY_JSON, json) }
            return tabs
        } finally {
            connection.disconnect()
        }
    }

    fun cached(context: Context): List<RemoteTab>? =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY_JSON, null)?.let(::parse)

    fun clear(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit { remove(KEY_JSON) }

    private fun parse(json: String): List<RemoteTab> {
        val tabs = JSONObject(json).optJSONObject("settings")?.optJSONArray("tabs") ?: return emptyList()
        return (0 until tabs.length()).map { index ->
            val tab = tabs.getJSONObject(index)
            RemoteTab(
                title = tab.getString("title"),
                path = tab.getString("path"),
                icon = tab.optString("icon").takeIf { it.isNotEmpty() },
                image = tab.optString("image").takeIf { it.isNotEmpty() }
            )
        }
    }
}
