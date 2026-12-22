package com.commutatus.catalyst

import android.content.Intent
import android.os.Bundle
import android.view.View
import android.widget.TextView
import androidx.appcompat.app.AppCompatActivity
import androidx.lifecycle.lifecycleScope
import dev.hotwire.core.config.Hotwire
import dev.hotwire.core.turbo.config.PathConfiguration
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * Loads Catalyst's path configuration, then opens MainActivity with one tab per `settings.tabs` entry.
 * Signed out there are no tabs, so this runs again once the user signs in (see WebFragment).
 */
class LaunchActivity : AppCompatActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (BuildConfig.DEBUG) intent.getStringExtra("baseUrl")?.let { AppConfig.setBaseUrl(this, it) }
        setContentView(R.layout.activity_launch)
        findViewById<View>(R.id.retry).setOnClickListener { load() }
        load()
    }

    private fun load() {
        showLoading()
        val url = AppConfig.pathConfigurationUrl(this)

        lifecycleScope.launch {
            val result = withContext(Dispatchers.IO) { runCatching { RemoteTabs.fetch(this@LaunchActivity) } }
            result.onSuccess {
                Hotwire.loadPathConfiguration(
                    context = this@LaunchActivity,
                    location = PathConfiguration.Location(remoteFileUrl = url),
                    options = PathConfiguration.LoaderOptions(httpHeaders = AppConfig.requestHeaders(this@LaunchActivity))
                )
                startActivity(Intent(this@LaunchActivity, MainActivity::class.java))
                finish()
            }.onFailure { showError(getString(R.string.config_load_failed, url, it.message ?: it.toString())) }
        }
    }

    private fun showLoading() {
        findViewById<View>(R.id.progress).visibility = View.VISIBLE
        findViewById<View>(R.id.message).visibility = View.GONE
        findViewById<View>(R.id.retry).visibility = View.GONE
    }

    private fun showError(message: String) {
        findViewById<View>(R.id.progress).visibility = View.GONE
        findViewById<TextView>(R.id.message).apply { text = message; visibility = View.VISIBLE }
        findViewById<View>(R.id.retry).visibility = View.VISIBLE
    }
}
