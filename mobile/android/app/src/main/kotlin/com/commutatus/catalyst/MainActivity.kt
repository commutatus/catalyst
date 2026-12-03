package com.commutatus.catalyst

import android.content.Intent
import android.os.Bundle
import android.view.ViewGroup
import android.webkit.CookieManager
import android.widget.FrameLayout
import androidx.activity.enableEdgeToEdge
import androidx.fragment.app.FragmentContainerView
import com.google.android.material.bottomnavigation.BottomNavigationView
import dev.hotwire.navigation.activities.HotwireActivity
import dev.hotwire.navigation.navigator.NavigatorConfiguration
import dev.hotwire.navigation.navigator.NavigatorHost
import dev.hotwire.navigation.tabs.HotwireBottomNavigationController
import dev.hotwire.navigation.tabs.HotwireBottomTab
import dev.hotwire.navigation.tabs.navigatorConfigurations
import dev.hotwire.navigation.util.applyDefaultImeWindowInsets

/** A bottom tab (and its own Navigator) per `settings.tabs` entry in Catalyst's path configuration. */
class MainActivity : HotwireActivity() {
    private lateinit var tabs: List<HotwireBottomTab>
    private var menuTabIndex: Int? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Built before super.onCreate(): HotwireActivity reads navigatorConfigurations() there.
        tabs = buildTabs()
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)

        if (tabs.isEmpty()) {
            startActivity(Intent(this, LaunchActivity::class.java))
            finish()
            return
        }

        setContentView(R.layout.activity_main)
        findViewById<ViewGroup>(R.id.root).applyDefaultImeWindowInsets()
        addNavigatorHosts(savedInstanceState == null)

        val bottomNavigationView = findViewById<BottomNavigationView>(R.id.bottom_nav)
        bottomNavigationView.visibility = if (tabs.size > 1) ViewGroup.VISIBLE else ViewGroup.GONE
        val bottomNavigationController = HotwireBottomNavigationController(
            activity = this,
            view = bottomNavigationView,
            lazyLoadTabs = true
        )
        bottomNavigationController.load(tabs)
        bottomNavigationController.setOnTabSelectedListener { _, _ -> resetMenuTab() }
    }

    override fun onStop() {
        CookieManager.getInstance().flush()
        super.onStop()
    }

    override fun navigatorConfigurations() = tabs.navigatorConfigurations.ifEmpty {
        // HotwireActivity needs at least one configuration even while redirecting to LaunchActivity.
        listOf(NavigatorConfiguration("main", AppConfig.url(this, AppConfig.mountPath), HOST_IDS[0]))
    }

    private fun buildTabs(): List<HotwireBottomTab> {
        val remoteTabs = RemoteTabs.cached(this) ?: return emptyList()
        val entries = remoteTabs.ifEmpty { listOf(RemoteTab(getString(R.string.app_name), AppConfig.mountPath, null)) }
            .take(HOST_IDS.size)
        val menuPath = "${AppConfig.mountPath}/hotwire_native/menu"
        menuTabIndex = entries.indexOfFirst { it.path == menuPath }.takeIf { it >= 0 }

        return entries.mapIndexed { index, tab ->
            HotwireBottomTab(
                title = tab.title,
                iconResId = tab.iconResId(this),
                configuration = NavigatorConfiguration(
                    name = "tab-$index",
                    startLocation = AppConfig.url(this, tab.path),
                    navigatorHostId = HOST_IDS[index]
                )
            )
        }
    }

    // More is a menu, not a content section, so its pushed pages don't survive tab selection.
    private fun resetMenuTab() {
        val index = menuTabIndex ?: return
        val hostId = tabs.getOrNull(index)?.configuration?.navigatorHostId ?: return
        val host = supportFragmentManager.findFragmentById(hostId) as? NavigatorHost ?: return
        host.navigator.clearAll()
    }

    /** NavigatorHosts normally come from the layout; here there is one per server-defined tab. */
    private fun addNavigatorHosts(addFragments: Boolean) {
        val container = findViewById<FrameLayout>(R.id.navigator_hosts)
        val transaction = supportFragmentManager.beginTransaction()

        tabs.forEach { tab ->
            val hostId = tab.configuration.navigatorHostId
            container.addView(FragmentContainerView(this).apply { id = hostId }, FrameLayout.LayoutParams(-1, -1))
            if (addFragments) transaction.add(hostId, NavigatorHost())
        }

        if (addFragments) transaction.commitNow()
    }

    companion object {
        private val HOST_IDS = listOf(
            R.id.navigator_host_0, R.id.navigator_host_1, R.id.navigator_host_2,
            R.id.navigator_host_3, R.id.navigator_host_4
        )
    }
}
