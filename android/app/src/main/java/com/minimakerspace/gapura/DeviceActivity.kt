package com.minimakerspace.gapura

import android.app.Activity
import android.app.AlertDialog
import android.content.Intent
import android.graphics.Bitmap
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.http.SslError
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.View
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.webkit.RenderProcessGoneDetail
import android.webkit.SslErrorHandler
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Button
import android.widget.FrameLayout
import android.widget.TextView
import android.widget.Toast

class DeviceActivity : Activity() {
    private val handler = Handler(Looper.getMainLooper())
    private val connectivity by lazy { checkNotNull(getSystemService(ConnectivityManager::class.java)) }
    private lateinit var device: SavedDevice
    private lateinit var frame: FrameLayout
    private lateinit var progress: View
    private lateinit var messagePanel: View
    private lateinit var messageTitle: TextView
    private lateinit var messageBody: TextView
    private lateinit var openButton: Button
    private lateinit var wifiButton: Button
    private var session: DeviceWebSession? = null
    private var loadTimeout: Runnable? = null
    private var sessionNetworks = emptySet<Network>()
    private var watchingNetworks = false

    private val networkCallback = object : ConnectivityManager.NetworkCallback() {
        override fun onAvailable(network: Network) {
            if (session != null && network !in sessionNetworks) networkChanged()
        }

        override fun onLost(network: Network) {
            if (session != null && network in sessionNetworks) networkChanged()
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val id = intent.getStringExtra(EXTRA_ID)
        val saved = runCatching { DeviceLibrary(this).load().firstOrNull { it.id == id } }.getOrNull()
        if (saved == null) {
            Toast.makeText(this, R.string.device_unavailable, Toast.LENGTH_LONG).show()
            finish()
            return
        }
        device = saved

        setContentView(R.layout.activity_device)
        findViewById<View>(R.id.viewer_root).applyGapuraWindowInsets()
        frame = findViewById(R.id.web_frame)
        progress = findViewById(R.id.load_progress)
        messagePanel = findViewById(R.id.session_message)
        messageTitle = findViewById(R.id.session_title)
        messageBody = findViewById(R.id.session_body)
        openButton = findViewById(R.id.retry_open)
        wifiButton = findViewById(R.id.wifi_settings)
        findViewById<TextView>(R.id.active_name).text = device.name
        findViewById<TextView>(R.id.active_address).text = device.address.url
        findViewById<View>(R.id.back_to_devices).setOnClickListener { finish() }
        openButton.setOnClickListener { requestOpen() }
        wifiButton.setOnClickListener { startActivity(Intent(Settings.ACTION_WIFI_SETTINGS)) }

        showReady()
        if (savedInstanceState == null) requestOpen()
    }

    override fun onStart() {
        super.onStart()
        if (!::device.isInitialized) return
        val request = NetworkRequest.Builder()
            .addTransportType(NetworkCapabilities.TRANSPORT_WIFI)
            .addTransportType(NetworkCapabilities.TRANSPORT_ETHERNET)
            .build()
        connectivity.registerNetworkCallback(request, networkCallback, handler)
        watchingNetworks = true
    }

    override fun onPause() {
        if (session != null) {
            closeSession()
            showReady()
        }
        super.onPause()
    }

    override fun onStop() {
        if (watchingNetworks) {
            connectivity.unregisterNetworkCallback(networkCallback)
            watchingNetworks = false
        }
        super.onStop()
    }

    private fun requestOpen() {
        if (device.address.usesHttp) {
            AlertDialog.Builder(this)
                .setTitle(R.string.http_title)
                .setMessage(getString(R.string.http_message, device.address.url))
                .setNegativeButton(android.R.string.cancel, null)
                .setPositiveButton(R.string.open) { _, _ -> startSession() }
                .show()
        } else {
            startSession()
        }
    }

    private fun startSession() {
        closeSession()
        val opened = try {
            DeviceWebSession.open(this)
        } catch (_: RuntimeException) {
            null
        }
        if (opened == null) {
            showMessage(
                R.string.webview_title, getString(R.string.webview_message), R.string.try_again, showWifi = false,
            )
            return
        }

        sessionNetworks = localNetworks()
        session = opened
        val view = opened.view
        view.visibility = View.INVISIBLE
        view.webViewClient = DeviceWebClient()
        frame.addView(view, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
        showLoading(view)
        view.loadUrl(device.address.url)
    }

    @Suppress("DEPRECATION")
    private fun localNetworks(): Set<Network> = connectivity.allNetworks.filter { network ->
        val capabilities = connectivity.getNetworkCapabilities(network)
        capabilities?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true ||
            capabilities?.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) == true
    }.toSet()

    private fun showLoading(view: WebView) {
        view.visibility = View.INVISIBLE
        messagePanel.visibility = View.GONE
        progress.visibility = View.VISIBLE
        cancelTimeout()
        val timeout = Runnable {
            fail(view, R.string.connection_failed, getString(R.string.timeout_message))
        }
        loadTimeout = timeout
        handler.postDelayed(timeout, LOAD_TIMEOUT_MS)
    }

    private fun cancelTimeout() {
        loadTimeout?.let(handler::removeCallbacks)
        loadTimeout = null
    }

    private fun closeSession(rendererGone: Boolean = false) {
        cancelTimeout()
        val closing = session
        session = null
        closing?.close(rendererGone)
    }

    private fun showReady() {
        showMessage(R.string.ready_title, getString(R.string.ready_message), R.string.open_device, true)
    }

    private fun networkChanged() {
        closeSession()
        showMessage(
            R.string.network_changed, getString(R.string.network_changed_message), R.string.open_device, true,
        )
    }

    private fun fail(view: WebView, title: Int, detail: String, rendererGone: Boolean = false) {
        if (session?.view !== view) return
        closeSession(rendererGone)
        showMessage(title, detail, R.string.try_again, true)
    }

    private fun showMessage(title: Int, detail: String, action: Int, showWifi: Boolean) {
        progress.visibility = View.GONE
        messageTitle.setText(title)
        messageBody.text = detail
        openButton.setText(action)
        wifiButton.visibility = if (showWifi) View.VISIBLE else View.GONE
        messagePanel.visibility = View.VISIBLE
    }

    private inner class DeviceWebClient : WebViewClient() {
        override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
            if (!request.isForMainFrame || device.address.hasSameOrigin(request.url.toString())) return false
            if (view.visibility == View.VISIBLE) {
                Toast.makeText(this@DeviceActivity, R.string.navigation_message, Toast.LENGTH_LONG).show()
            } else {
                handler.post { fail(view, R.string.navigation_blocked, getString(R.string.navigation_message)) }
            }
            return true
        }

        override fun onPageStarted(view: WebView, url: String, favicon: Bitmap?) {
            if (session?.view !== view) return
            showLoading(view)
            if (!device.address.hasSameOrigin(url)) {
                view.stopLoading()
                handler.post { fail(view, R.string.navigation_blocked, getString(R.string.navigation_message)) }
            }
        }

        override fun onPageCommitVisible(view: WebView, url: String) {
            if (session?.view !== view) return
            if (device.address.hasSameOrigin(url)) {
                cancelTimeout()
                progress.visibility = View.GONE
                view.visibility = View.VISIBLE
            } else {
                handler.post { fail(view, R.string.navigation_blocked, getString(R.string.navigation_message)) }
            }
        }

        override fun onReceivedError(view: WebView, request: WebResourceRequest, error: WebResourceError) {
            if (request.isForMainFrame) {
                fail(view, R.string.connection_failed, getString(R.string.connection_failed_message))
            }
        }

        override fun onReceivedHttpError(
            view: WebView,
            request: WebResourceRequest,
            errorResponse: WebResourceResponse,
        ) {
            if (request.isForMainFrame) {
                fail(view, R.string.connection_failed, getString(R.string.server_error, errorResponse.statusCode))
            }
        }

        override fun onReceivedSslError(view: WebView, sslHandler: SslErrorHandler, error: SslError) {
            sslHandler.cancel()
            fail(view, R.string.certificate_error, getString(R.string.certificate_error_message))
        }

        override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail): Boolean {
            fail(view, R.string.connection_failed, getString(R.string.renderer_error), rendererGone = true)
            return true
        }
    }

    companion object {
        private const val LOAD_TIMEOUT_MS = 30_000L
        internal const val EXTRA_ID = "com.minimakerspace.gapura.DEVICE_ID"
    }
}
