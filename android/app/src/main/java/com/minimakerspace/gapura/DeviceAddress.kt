package com.minimakerspace.gapura

import java.net.InetAddress
import java.net.URI
import java.net.URISyntaxException
import java.net.UnknownHostException

internal class DeviceAddress private constructor(
    val url: String,
    private val origin: Origin,
) {
    val usesHttp: Boolean get() = origin.scheme == "http"

    fun hasSameOrigin(url: String): Boolean = origin == parse(url)?.origin

    private data class Origin(val scheme: String, val host: String, val port: Int)

    companion object {
        private val numericLabel = Regex("(?:[0-9]+|0[xX][0-9a-fA-F]*)")

        fun parse(input: String): DeviceAddress? {
            val uri = try {
                URI(input.trim())
            } catch (_: URISyntaxException) {
                return null
            }
            val scheme = uri.scheme?.lowercase() ?: return null
            val defaultPort = when (scheme) {
                "http" -> 80
                "https" -> 443
                else -> return null
            }
            if (uri.rawUserInfo != null) return null
            val host = normalizeHost(uri.host ?: return null) ?: return null
            val port = if (uri.port == -1) defaultPort else uri.port
            if (port !in 1..65535) return null

            val url = uri.toASCIIString().replaceRange(0, uri.scheme.length, scheme)
            return DeviceAddress(url, Origin(scheme, host, port))
        }

        private fun normalizeHost(host: String): String? {
            if (host.startsWith("[")) {
                val literal = host.removeSurrounding("[", "]")
                if ('%' in literal) return null
                return try {
                    // URI has already checked that the bracketed host is an IPv6 literal.
                    "[" + InetAddress.getByName(literal).hostAddress + "]"
                } catch (_: UnknownHostException) {
                    null
                }
            }
            val labels = host.removeSuffix(".").split('.')
            if (numericLabel.matches(labels.last())) {
                // Avoid browser interpretations of abbreviated, octal, or hexadecimal IPv4.
                if (labels.size != 4 || labels.any {
                        (it.toIntOrNull() ?: -1) !in 0..255 || it.length > 1 && it.startsWith('0')
                    }
                ) return null
                return labels.joinToString(".")
            }
            return host.lowercase()
        }
    }
}
