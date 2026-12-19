package com.follow.clash.service

import android.net.ConnectivityManager
import android.net.LinkProperties
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import androidx.core.content.getSystemService
import com.follow.clash.common.GlobalState
import com.follow.clash.core.Core
import java.net.Inet4Address
import java.net.Inet6Address
import java.net.InetAddress
// Older callbacks may deliver properties or loss after a new network won.
internal class NetworkSelection<N : Any, P> {
    var selected: N? = null
        private set
    var properties: P? = null
        private set
    private var published: N? = null

    fun available(network: N) {
        if (selected != network) {
            selected = network
            properties = null
        }
    }

    fun lost(network: N) {
        if (selected == network) {
            selected = null
            properties = null
        }
    }

    fun update(network: N, value: P) {
        if (selected == network) properties = value
    }

    fun publish(): Boolean {
        val next = selected ?: return false
        val changed = published != null && published != next
        published = next
        return changed
    }
}

// Outlives every service run: the Core also tests delays and updates providers
// while stopped, and a `system` nameserver has no upstream until DNS arrives here.
object NetworkObserver {

    private val selection = NetworkSelection<Network, LinkProperties>()
    private val connectivity by lazy {
        GlobalState.application.getSystemService<ConnectivityManager>()
    }
    private val handler by lazy {
        Handler(HandlerThread("NetworkObserve").apply { start() }.looper)
    }
    private var currentDnsList = listOf<String>()
    private var started = false

    private val request = NetworkRequest.Builder()
        .addCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN)
        .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
        .addCapability(NetworkCapabilities.NET_CAPABILITY_NOT_RESTRICTED)
        .build()

    private val callback = object : ConnectivityManager.NetworkCallback() {
        override fun onAvailable(network: Network) {
            handler.post {
                selection.available(network)
                scheduleUpdateDns()
            }
        }

        override fun onLost(network: Network) {
            handler.post {
                selection.lost(network)
                scheduleUpdateDns()
            }
        }

        override fun onLinkPropertiesChanged(network: Network, linkProperties: LinkProperties) {
            handler.post {
                selection.update(network, linkProperties)
                scheduleUpdateDns()
            }
        }
    }

    private val updateDnsTask = Runnable(::updateDns)

    // A switch arrives as a burst, and a network that just came up has no DNS
    // until its link properties follow; the Core flushes its cache per list.
    private fun scheduleUpdateDns() {
        handler.removeCallbacks(updateDnsTask)
        handler.postDelayed(updateDnsTask, DNS_UPDATE_DELAY_MILLIS)
    }

    @Synchronized
    fun start() {
        if (started) return
        runCatching {
            val manager = requireNotNull(connectivity)
            // On Android P and newer the app's default may be its own VPN.
            when {
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.S ->
                    manager.registerBestMatchingNetworkCallback(request, callback, handler)
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.P ->
                    manager.requestNetwork(request, callback, handler)
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.O ->
                    manager.registerDefaultNetworkCallback(callback, handler)
                else -> manager.registerDefaultNetworkCallback(callback)
            }
        }.onSuccess { started = true }
            .onFailure { error -> GlobalState.log("Unable to observe networks: $error") }
    }

    private fun updateDns() {
        val link = selection.properties ?: selection.selected?.let { connectivity?.getLinkProperties(it) }
        val dnsList = link?.dnsServers
            .orEmpty()
            .map { address -> address.asSocketAddressText(DNS_PORT) }
            .distinct()
        if (dnsList != currentDnsList) {
            currentDnsList = dnsList
            Core.updateDNS(dnsList.joinToString(","))
        }
        // Sockets protected onto the network we left stay bound to it; closing
        // them makes apps reconnect now instead of after a TCP timeout.
        if (selection.publish()) {
            Core.resetNetwork()
        }
    }
}

private const val DNS_PORT = 53
private const val DNS_UPDATE_DELAY_MILLIS = 200L

private fun InetAddress.asSocketAddressText(port: Int): String = when (this) {
    is Inet6Address -> "[$hostAddress]:$port"
    is Inet4Address -> "$hostAddress:$port"
    else -> error("Unsupported address type: ${javaClass.name}")
}
