package com.commutatus.catalyst

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.webkit.CookieManager
import dev.hotwire.navigation.destinations.HotwireDestinationDeepLink
import dev.hotwire.navigation.fragments.HotwireWebFragment

/**
 * The app's web screen. Catalyst's sign-in forms aren't Turbo forms, so signing in leaves the email
 * and OTP screens on the tab's back stack. Once a visit lands outside the sign-in pages after them,
 * the app starts over from LaunchActivity, which fetches the signed-in user's tabs: the session cookie
 * is shared, so every tab opens signed in and Back doesn't lead to sign-in. It starts over the same way
 * when a tab lands on a sign-in page, so a signed-out user isn't left with the previous user's tabs.
 */
@HotwireDestinationDeepLink(uri = "hotwire://fragment/web")
class WebFragment : HotwireWebFragment() {
    override fun onVisitCompleted(location: String, completedOffline: Boolean) {
        super.onVisitCompleted(location, completedOffline)

        val onSignInPage = isSignInPage(location)
        if (!onSignInPage && signingIn) {
            signingIn = false
            CookieManager.getInstance().flush()
            restart(activity ?: return)
            return
        }
        if (onSignInPage && !signingIn) {
            signingIn = true
            CookieManager.getInstance().flush()
            // Signed out, or the session ended: the tabs on screen belong to a user who is gone.
            val activity = activity ?: return
            if (RemoteTabs.cached(activity).orEmpty().isNotEmpty()) restart(activity)
        }
    }

    /** Starts over from LaunchActivity, which fetches the tabs of whoever is signed in now. */
    private fun restart(activity: Activity) {
        activity.startActivity(
            Intent(activity, LaunchActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
        )
    }

    companion object {
        private val signInPaths = listOf("/users/sign_in", "/sign_in_with_credentials", "/users/password", "/validate_")
        private var signingIn = false

        fun isSignInPage(location: String) =
            Uri.parse(location).path.orEmpty().let { path -> signInPaths.any { path.startsWith(it) } }
    }
}
