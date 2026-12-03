package org.babe.toietmoi.data

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.util.Base64
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.BufferedReader
import java.io.ByteArrayOutputStream
import java.io.InputStreamReader
import java.io.OutputStreamWriter
import java.net.HttpURLConnection
import java.net.URL

data class ConnectionConfig(
    val serverUrl: String = "",
    val pairingCode: String = "TOI-MOI-2711",
    val supabaseUrl: String = "",
    val supabasePublishableKey: String = ""
) {
    val hasSupabaseFallback: Boolean
        get() = supabaseUrl.isNotBlank() && supabasePublishableKey.isNotBlank()
}

enum class DeliveryChannel {
    DIRECT_PC,
    SUPABASE_CLOUD
}

data class DesktopState(
    val latestBody: String = "",
    val latestBadge: String = "",
    val messageCount: Int = 0,
    val photoCount: Int = 0,
    val isCloudFallback: Boolean = false
)

private class HttpStatusException(val statusCode: Int, message: String) : Exception(message)

class BabeApiClient(context: Context) {
    private val prefs = context.getSharedPreferences("babe_kde_prefs", Context.MODE_PRIVATE)

    fun loadConfig(): ConnectionConfig = ConnectionConfig(
        serverUrl = prefs.getString("server_url", "") ?: "",
        pairingCode = prefs.getString("pairing_code", "TOI-MOI-2711") ?: "TOI-MOI-2711",
        supabaseUrl = prefs.getString("supabase_url", "") ?: "",
        supabasePublishableKey = prefs.getString("supabase_publishable_key", "") ?: ""
    )

    fun saveConfig(config: ConnectionConfig) {
        prefs.edit()
            .putString("server_url", normalizeBaseUrl(config.serverUrl))
            .putString("pairing_code", config.pairingCode.trim())
            .putString("supabase_url", normalizeBaseUrl(config.supabaseUrl))
            .putString("supabase_publishable_key", config.supabasePublishableKey.trim())
            .apply()
    }

    /**
     * Extrait automatiquement l'URL Tailscale/LAN, le code couple et les paramètres
     * de secours Cloud Supabase (`sbUrl`, `sbKey`) d'un lien ou QR Code d'invitation.
     */
    fun parseInviteLink(
        rawInput: String,
        fallbackCode: String,
        fallbackSupabaseUrl: String = "",
        fallbackSupabaseKey: String = ""
    ): ConnectionConfig {
        val trimmed = rawInput.trim()
        val withScheme = if (trimmed.isNotEmpty() && !trimmed.startsWith("http://") && !trimmed.startsWith("https://")) {
            if (trimmed.contains(":8765")) "http://$trimmed" else "https://$trimmed"
        } else {
            trimmed
        }
        return try {
            val uri = Uri.parse(withScheme)
            val pairParam = uri.getQueryParameter("pair") ?: uri.getQueryParameter("code")
            val sbUrlParam = uri.getQueryParameter("sbUrl") ?: uri.getQueryParameter("supabaseUrl")
            val sbKeyParam = uri.getQueryParameter("sbKey") ?: uri.getQueryParameter("supabaseKey")
            val base = if (uri.scheme != null && uri.authority != null) {
                "${uri.scheme}://${uri.authority}"
            } else {
                withScheme
            }
            ConnectionConfig(
                serverUrl = normalizeBaseUrl(base),
                pairingCode = (pairParam ?: fallbackCode).trim(),
                supabaseUrl = normalizeBaseUrl(sbUrlParam ?: fallbackSupabaseUrl),
                supabasePublishableKey = (sbKeyParam ?: fallbackSupabaseKey).trim()
            )
        } catch (_: Exception) {
            ConnectionConfig(
                serverUrl = normalizeBaseUrl(withScheme),
                pairingCode = fallbackCode.trim(),
                supabaseUrl = normalizeBaseUrl(fallbackSupabaseUrl),
                supabasePublishableKey = fallbackSupabaseKey.trim()
            )
        }
    }

    private fun normalizeBaseUrl(url: String): String {
        val t = url.trim().trimEnd('/')
        if (t.isEmpty()) return ""
        return if (t.startsWith("http://") || t.startsWith("https://")) {
            t
        } else if (t.contains(":8765")) {
            "http://$t"
        } else {
            "https://$t"
        }
    }

    private fun validateTransportSecurity(baseUrl: String) {
        require(baseUrl.startsWith("http://") || baseUrl.startsWith("https://")) {
            "L'adresse doit commencer par http:// ou https://"
        }
        if (baseUrl.startsWith("http://")) {
            val host = (Uri.parse(baseUrl).host ?: "").lowercase()
            val isAllowedCleartextHost = host == "localhost"
                || host == "127.0.0.1"
                || host.endsWith(".ts.net")
                || host.endsWith(".local")
            require(isAllowedCleartextHost) {
                "Par sécurité Android (network_security_config), utilise HTTPS (ex: https://mon-pc.tailXXXX.ts.net) ou un nom local (.ts.net / .local)."
            }
        }
    }

    private fun shouldFallbackToCloud(error: Throwable, config: ConnectionConfig): Boolean {
        if (!config.hasSupabaseFallback) return false
        if (error is HttpStatusException) {
            // Ne bascule pas en cas de code couple invalide (401/403), erreur 400 ou rate-limit 429
            return error.statusCode >= 500
        }
        // Timeout, PC éteint, connexion refusée, DNS indisponible -> bascule Cloud 24h/24
        return true
    }

    suspend fun fetchState(config: ConnectionConfig): Result<DesktopState> = withContext(Dispatchers.IO) {
        runCatching {
            val base = normalizeBaseUrl(config.serverUrl)
            if (base.isNotBlank()) {
                val directResult = runCatching { fetchDirectState(base, config.pairingCode) }
                if (directResult.isSuccess) {
                    return@runCatching directResult.getOrThrow()
                }
                val err = directResult.exceptionOrNull()!!
                if (!shouldFallbackToCloud(err, config)) {
                    throw err
                }
            }

            if (config.hasSupabaseFallback) {
                callSupabaseEdge(
                    config,
                    JSONObject().apply {
                        put("action", "ping")
                        put("pairingCode", config.pairingCode.trim())
                    }
                )
                return@runCatching DesktopState(
                    latestBody = "",
                    latestBadge = "Cloud 24h/24 · PC en veille",
                    messageCount = 0,
                    photoCount = 0,
                    isCloudFallback = true
                )
            }

            error("Aucune adresse PC ou Cloud Supabase configurée.")
        }
    }

    private fun fetchDirectState(base: String, pairingCode: String): DesktopState {
        validateTransportSecurity(base)
        val conn = (URL("$base/api/state").openConnection() as HttpURLConnection).apply {
            requestMethod = "GET"
            connectTimeout = 6000
            readTimeout = 6000
            setRequestProperty("X-Pairing-Code", pairingCode.trim())
            setRequestProperty("Accept", "application/json")
        }
        val code: Int
        val body: String
        try {
            code = conn.responseCode
            val stream = if (code in 200..299) conn.inputStream else conn.errorStream
            body = stream?.let { BufferedReader(InputStreamReader(it)).use { r -> r.readText() } } ?: ""
        } finally {
            conn.disconnect()
        }

        if (code !in 200..299) {
            val err = runCatching { JSONObject(body).optString("error") }.getOrNull()
            throw HttpStatusException(code, if (!err.isNullOrBlank()) err else "Erreur HTTP $code")
        }

        val json = JSONObject(body)
        val latest = json.optJSONObject("latestMessage")
        return DesktopState(
            latestBody = latest?.optString("body", "") ?: "",
            latestBadge = latest?.optString("timeBadge", "") ?: "",
            messageCount = json.optJSONArray("messages")?.length() ?: 0,
            photoCount = json.optJSONArray("photos")?.length() ?: 0,
            isCloudFallback = false
        )
    }

    suspend fun sendMorningMessage(
        config: ConnectionConfig,
        body: String,
        scheduledTime: String,
        deliverImmediately: Boolean
    ): Result<DeliveryChannel> = withContext(Dispatchers.IO) {
        runCatching {
            val cleanBody = body.trim()
            val cleanTime = scheduledTime.ifBlank { "07:30" }
            val base = normalizeBaseUrl(config.serverUrl)

            if (base.isNotBlank()) {
                val directPayload = JSONObject().apply {
                    put("pairingCode", config.pairingCode.trim())
                    put("body", cleanBody)
                    put("senderNote", "Un message d'elle, rien que pour toi.")
                    put("scheduledTime", cleanTime)
                    put("deliverImmediately", deliverImmediately)
                }
                val directResult = runCatching { postJson(base, config.pairingCode, "/api/messages", directPayload) }
                if (directResult.isSuccess) {
                    return@runCatching DeliveryChannel.DIRECT_PC
                }
                val err = directResult.exceptionOrNull()!!
                if (!shouldFallbackToCloud(err, config)) {
                    throw err
                }
            }

            if (config.hasSupabaseFallback) {
                callSupabaseEdge(
                    config,
                    JSONObject().apply {
                        put("action", "send_message")
                        put("pairingCode", config.pairingCode.trim())
                        put("body", cleanBody)
                        put("senderNote", "Un message d'elle, rien que pour toi.")
                        put("scheduledTime", cleanTime)
                        put("deliverImmediately", deliverImmediately)
                    }
                )
                return@runCatching DeliveryChannel.SUPABASE_CLOUD
            }

            error("PC inaccessible et aucun secours Cloud Supabase configuré.")
        }
    }

    /**
     * Lit, redimensionne (max 1600px) et compresse en JPEG (88%) sur Dispatchers.IO
     * pour éviter les OOM, freezes UI et rejets HTTP 413 (>15 Mo) sur les photos haute résolution.
     */
    suspend fun uploadPhotoFromUri(
        context: Context,
        config: ConnectionConfig,
        uri: Uri,
        caption: String,
        setAsFavorite: Boolean
    ): Result<DeliveryChannel> = withContext(Dispatchers.IO) {
        runCatching {
            val resolver = context.contentResolver
            val boundsOpts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, boundsOpts) }
                ?: error("Impossible de lire la photo sélectionnée.")

            var sampleSize = 1
            val maxDim = 1600
            while (boundsOpts.outWidth / sampleSize > maxDim * 2 || boundsOpts.outHeight / sampleSize > maxDim * 2) {
                sampleSize *= 2
            }

            val decodeOpts = BitmapFactory.Options().apply { inSampleSize = sampleSize }
            val decoded = resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, decodeOpts) }
                ?: error("Format d'image non supporté.")

            val scaled = if (decoded.width > maxDim || decoded.height > maxDim) {
                val ratio = maxDim.toFloat() / maxOf(decoded.width, decoded.height).toFloat()
                val w = (decoded.width * ratio).toInt().coerceAtLeast(1)
                val h = (decoded.height * ratio).toInt().coerceAtLeast(1)
                Bitmap.createScaledBitmap(decoded, w, h, true).also {
                    if (it != decoded) decoded.recycle()
                }
            } else {
                decoded
            }

            val jpegBytes = ByteArrayOutputStream().use { out ->
                scaled.compress(Bitmap.CompressFormat.JPEG, 88, out)
                scaled.recycle()
                out.toByteArray()
            }

            val b64 = Base64.encodeToString(jpegBytes, Base64.NO_WRAP)
            val dataUrl = "data:image/jpeg;base64,$b64"
            val cleanCaption = caption.ifBlank { "Notre petit coin à nous." }
            val base = normalizeBaseUrl(config.serverUrl)

            if (base.isNotBlank()) {
                val directPayload = JSONObject().apply {
                    put("pairingCode", config.pairingCode.trim())
                    put("caption", cleanCaption)
                    put("imageDataUrl", dataUrl)
                    put("setAsFavorite", setAsFavorite)
                }
                val directResult = runCatching { postJson(base, config.pairingCode, "/api/photos", directPayload) }
                if (directResult.isSuccess) {
                    return@runCatching DeliveryChannel.DIRECT_PC
                }
                val err = directResult.exceptionOrNull()!!
                if (!shouldFallbackToCloud(err, config)) {
                    throw err
                }
            }

            if (config.hasSupabaseFallback) {
                callSupabaseEdge(
                    config,
                    JSONObject().apply {
                        put("action", "send_photo")
                        put("pairingCode", config.pairingCode.trim())
                        put("caption", cleanCaption)
                        put("imageDataUrl", dataUrl)
                        put("setAsFavorite", setAsFavorite)
                    }
                )
                return@runCatching DeliveryChannel.SUPABASE_CLOUD
            }

            error("PC inaccessible et aucun secours Cloud Supabase configuré.")
        }
    }

    private fun postJson(base: String, pairingCode: String, path: String, payload: JSONObject) {
        validateTransportSecurity(base)
        val conn = (URL("$base$path").openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            doOutput = true
            connectTimeout = 8000
            readTimeout = 15000
            setRequestProperty("Content-Type", "application/json; charset=utf-8")
            setRequestProperty("X-Pairing-Code", pairingCode.trim())
        }
        val code: Int
        val resp: String
        try {
            OutputStreamWriter(conn.outputStream, Charsets.UTF_8).use { writer ->
                writer.write(payload.toString())
            }
            code = conn.responseCode
            val stream = if (code in 200..299) conn.inputStream else conn.errorStream
            resp = stream?.let { BufferedReader(InputStreamReader(it)).use { r -> r.readText() } } ?: ""
        } finally {
            conn.disconnect()
        }
        if (code !in 200..299) {
            val err = runCatching { JSONObject(resp).optString("error") }.getOrNull()
            throw HttpStatusException(code, if (!err.isNullOrBlank()) err else "Erreur HTTP $code")
        }
    }

    private fun callSupabaseEdge(config: ConnectionConfig, payload: JSONObject) {
        val sbBase = normalizeBaseUrl(config.supabaseUrl)
        require(sbBase.startsWith("https://")) {
            "L'URL Supabase doit utiliser HTTPS."
        }
        val conn = (URL("$sbBase/functions/v1/companion-api").openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            doOutput = true
            connectTimeout = 12000
            readTimeout = 20000
            setRequestProperty("Content-Type", "application/json; charset=utf-8")
            setRequestProperty("apikey", config.supabasePublishableKey.trim())
            setRequestProperty("X-Pairing-Code", config.pairingCode.trim())
        }
        val code: Int
        val resp: String
        try {
            OutputStreamWriter(conn.outputStream, Charsets.UTF_8).use { writer ->
                writer.write(payload.toString())
            }
            code = conn.responseCode
            val stream = if (code in 200..299) conn.inputStream else conn.errorStream
            resp = stream?.let { BufferedReader(InputStreamReader(it)).use { r -> r.readText() } } ?: ""
        } finally {
            conn.disconnect()
        }
        if (code !in 200..299) {
            val err = runCatching { JSONObject(resp).optString("error") }.getOrNull()
            throw HttpStatusException(code, if (!err.isNullOrBlank()) err else "Erreur Cloud HTTP $code")
        }
    }
}
