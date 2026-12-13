package com.minimakerspace.gapura

import android.annotation.SuppressLint
import android.content.Context
import android.view.ViewGroup
import android.webkit.WebSettings
import android.webkit.WebView
import androidx.webkit.ProfileStore
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature
import java.util.UUID

internal class DeviceWebSession private constructor(val view: WebView, private val profile: String) {
    fun close(rendererGone: Boolean = false) {
        (view.parent as? ViewGroup)?.removeView(view)
        if (!rendererGone) view.stopLoading()
        view.destroy()
        deleteProfile(profile)
    }

    companion object {
        private const val PREFIX = "gapura-session-"

        @SuppressLint("SetJavaScriptEnabled")
        fun open(context: Context): DeviceWebSession? {
            if (!WebViewFeature.isFeatureSupported(WebViewFeature.MULTI_PROFILE)) return null

            ProfileStore.getInstance().allProfileNames
                .filter { it.startsWith(PREFIX) }
                .forEach(::deleteProfile)

            val profile = PREFIX + UUID.randomUUID()
            val view = WebView(context)
            try {
                WebViewCompat.setProfile(view, profile)
                view.settings.apply {
                    javaScriptEnabled = true
                    domStorageEnabled = true
                    allowFileAccess = false
                    allowContentAccess = false
                    mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
                    cacheMode = WebSettings.LOAD_DEFAULT
                }
                return DeviceWebSession(view, profile)
            } catch (error: RuntimeException) {
                view.destroy()
                deleteProfile(profile)
                throw error
            }
        }

        private fun deleteProfile(profile: String) {
            if (!WebViewFeature.isFeatureSupported(WebViewFeature.MULTI_PROFILE)) return
            try {
                ProfileStore.getInstance().deleteProfile(profile)
            } catch (_: IllegalStateException) {
                // A live or still-loaded profile can be reclaimed on a later process start.
            }
        }
    }
}
