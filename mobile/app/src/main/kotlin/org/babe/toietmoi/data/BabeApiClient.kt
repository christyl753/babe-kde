package org.babe.toietmoi.data

import android.content.Context
import android.net.Uri
import android.util.Base64
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.io.OutputStreamWriter
import java.net.HttpURLConnection
import java.net.URL

data class ConnectionConfig(
    val serverUrl: String = "",
    val pairingCode: String = "TOI-MOI-2711"
)

data class DesktopState(
    val latestBody: String = "",
    val latestBadge: String = "",
    val messageCount: Int = 0,
    val photoCount: Int = 0
)

class BabeApiClient(context: Context) {
    private val prefs = context.getSharedPreferences("babe_kde_prefs", Context.MODE_PRIVATE)

    fun loadConfig(): ConnectionConfig = ConnectionConfig(
        serverUrl = prefs.getString("server_url", "") ?: "",
        pairingCode = prefs.getString("pairing_code", "TOI-MOI-2711") ?: "TOI-MOI-2711"
    )

    fun saveConfig(config: ConnectionConfig) {
        prefs.edit()
            .putString("server_url", normalizeBaseUrl(config.serverUrl))
            .putString("pairing_code", config.pairingCode.trim())
            .apply()
    }

    /**
     * Extrait automatiquement l'URL de base et le code couple si l'utilisateur colle
     * un lien complet d'invitation (ex: https://xxx.trycloudflare.com/?pair=TOI-MOI-2711).
     */
    fun parseInviteLink(rawInput: String, fallbackCode: String): ConnectionConfig {
        val trimmed = rawInput.trim()
        return try {
            val uri = Uri.parse(trimmed)
            val pairParam = uri.getQueryParameter("pair") ?: uri.getQueryParameter("code")
            val base = if (uri.scheme != null && uri.authority != null) {
                "${uri.scheme}://${uri.authority}"
            } else {
                trimmed
            }
            ConnectionConfig(
                serverUrl = normalizeBaseUrl(base),
                pairingCode = (pairParam ?: fallbackCode).trim()
            )
        } catch (_: Exception) {
            ConnectionConfig(normalizeBaseUrl(trimmed), fallbackCode.trim())
        }
    }

    private fun normalizeBaseUrl(url: String): String = url.trim().trimEnd('/')

    private fun validateTransportSecurity(baseUrl: String) {
        require(baseUrl.startsWith("http://") || baseUrl.startsWith("https://")) {
            "L'adresse doit commencer par http:// ou https://"
        }
        if (baseUrl.startsWith("http://")) {
            val host = (Uri.parse(baseUrl).host ?: "").lowercase()
            val isPrivateHost = host == "localhost"
                || host == "127.0.0.1"
                || host.startsWith("192.168.")
                || host.startsWith("10.")
                || Regex("^172\\.(1[6-9]|2[0-9]|3[0-1])\\.").containsMatchIn(host)
                || Regex("^100\\.(6[4-9]|[7-9][0-9]|1[0-1][0-9]|12[0-7])\\.").containsMatchIn(host) // Tailscale CGNAT
                || host.endsWith(".ts.net")
                || host.endsWith(".local")
            require(isPrivateHost) {
                "Par sécurité, HTTPS est obligatoire pour une adresse publique Internet (HTTP réservé au Wi-Fi local ou Tailscale)."
            }
        }
    }

    suspend fun fetchState(config: ConnectionConfig): Result<DesktopState> = withContext(Dispatchers.IO) {
        runCatching {
            val base = normalizeBaseUrl(config.serverUrl)
            validateTransportSecurity(base)
            val conn = (URL("$base/api/state").openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = 8000
                readTimeout = 8000
                setRequestProperty("X-Pairing-Code", config.pairingCode.trim())
                setRequestProperty("Accept", "application/json")
            }
            val code = conn.responseCode
            val stream = if (code in 200..299) conn.inputStream else conn.errorStream
            val body = stream?.let { BufferedReader(InputStreamReader(it)).use { r -> r.readText() } } ?: ""
            conn.disconnect()

            if (code !in 200..299) {
                val err = runCatching { JSONObject(body).optString("error") }.getOrNull()
                error(if (!err.isNullOrBlank()) err else "Erreur HTTP $code")
            }

            val json = JSONObject(body)
            val latest = json.optJSONObject("latestMessage")
            DesktopState(
                latestBody = latest?.optString("body", "") ?: "",
                latestBadge = latest?.optString("timeBadge", "") ?: "",
                messageCount = json.optJSONArray("messages")?.length() ?: 0,
                photoCount = json.optJSONArray("photos")?.length() ?: 0
            )
        }
    }

    suspend fun sendMorningMessage(
        config: ConnectionConfig,
        body: String,
        scheduledTime: String,
        deliverImmediately: Boolean
    ): Result<Unit> = withContext(Dispatchers.IO) {
        runCatching {
            val payload = JSONObject().apply {
                put("pairingCode", config.pairingCode.trim())
                put("body", body.trim())
                put("senderNote", "Un message d'elle, rien que pour toi.")
                put("scheduledTime", scheduledTime.ifBlank { "07:30" })
                put("deliverImmediately", deliverImmediately)
            }
            postJson(config, "/api/messages", payload)
        }
    }

    suspend fun uploadPhoto(
        config: ConnectionConfig,
        imageBytes: ByteArray,
        mimeType: String,
        caption: String,
        setAsFavorite: Boolean
    ): Result<Unit> = withContext(Dispatchers.IO) {
        runCatching {
            val b64 = Base64.encodeToString(imageBytes, Base64.NO_WRAP)
            val payload = JSONObject().apply {
                put("pairingCode", config.pairingCode.trim())
                put("caption", caption.ifBlank { "Notre petit coin à nous." })
                put("imageDataUrl", "data:$mimeType;base64,$b64")
                put("setAsFavorite", setAsFavorite)
            }
            postJson(config, "/api/photos", payload)
        }
    }

    private fun postJson(config: ConnectionConfig, path: String, payload: JSONObject) {
        val base = normalizeBaseUrl(config.serverUrl)
        validateTransportSecurity(base)
        val conn = (URL("$base$path").openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            doOutput = true
            connectTimeout = 12000
            readTimeout = 15000
            setRequestProperty("Content-Type", "application/json; charset=utf-8")
            setRequestProperty("X-Pairing-Code", config.pairingCode.trim())
        }
        OutputStreamWriter(conn.outputStream, Charsets.UTF_8).use { writer ->
            writer.write(payload.toString())
        }
        val code = conn.responseCode
        val stream = if (code in 200..299) conn.inputStream else conn.errorStream
        val resp = stream?.let { BufferedReader(InputStreamReader(it)).use { r -> r.readText() } } ?: ""
        conn.disconnect()
        if (code !in 200..299) {
            val err = runCatching { JSONObject(resp).optString("error") }.getOrNull()
            error(if (!err.isNullOrBlank()) err else "Erreur HTTP $code")
        }
    }
}
