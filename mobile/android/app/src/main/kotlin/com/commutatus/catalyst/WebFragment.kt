package com.commutatus.catalyst

import android.content.Intent
import android.net.Uri
import dev.hotwire.navigation.destinations.HotwireDestinationDeepLink
import dev.hotwire.navigation.fragments.HotwireWebFragment

/**
 * The app's web screen. Catalyst's sign-in forms aren't Turbo forms, so signing in leaves the email
 * and OTP screens on the tab's back stack. Once a visit lands outside the sign-in pages after them,
 * the app starts over from LaunchActivity, which fetches the signed-in user's tabs: the session cookie
 * is shared, so every tab opens signed in and Back doesn't lead to sign-in.
 */
@HotwireDestinationDeepLink(uri = "hotwire://fragment/web")
class WebFragment : HotwireWebFragment() {
    override fun onVisitCompleted(location: String, completedOffline: Boolean) {
        super.onVisitCompleted(location, completedOffline)

        val onSignInPage = isSignInPage(location)
        if (!onSignInPage && signingIn) {
            signingIn = false
            val activity = activity ?: return
            activity.startActivity(
                Intent(activity, LaunchActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
            )
            return
        }
        if (onSignInPage) signingIn = true
    }

    companion object {
        private val signInPaths = listOf("/users/sign_in", "/sign_in_with_credentials", "/users/password")
        private var signingIn = false

        fun isSignInPage(location: String) =
            Uri.parse(location).path.orEmpty().let { path -> signInPaths.any { path.startsWith(it) } }
    }
}
