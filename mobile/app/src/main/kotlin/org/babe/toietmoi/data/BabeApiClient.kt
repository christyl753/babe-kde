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
        val withScheme = if (trimmed.isNotEmpty() && !trimmed.startsWith("http://") && !trimmed.startsWith("https://")) {
            if (trimmed.contains(":8765")) "http://$trimmed" else "https://$trimmed"
        } else {
            trimmed
        }
        return try {
            val uri = Uri.parse(withScheme)
            val pairParam = uri.getQueryParameter("pair") ?: uri.getQueryParameter("code")
            val base = if (uri.scheme != null && uri.authority != null) {
                "${uri.scheme}://${uri.authority}"
            } else {
                withScheme
            }
            ConnectionConfig(
                serverUrl = normalizeBaseUrl(base),
                pairingCode = (pairParam ?: fallbackCode).trim()
            )
        } catch (_: Exception) {
            ConnectionConfig(normalizeBaseUrl(withScheme), fallbackCode.trim())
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
    ): Result<Unit> = withContext(Dispatchers.IO) {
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
            val payload = JSONObject().apply {
                put("pairingCode", config.pairingCode.trim())
                put("caption", caption.ifBlank { "Notre petit coin à nous." })
                put("imageDataUrl", "data:image/jpeg;base64,$b64")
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
            error(if (!err.isNullOrBlank()) err else "Erreur HTTP $code")
        }
    }
}
