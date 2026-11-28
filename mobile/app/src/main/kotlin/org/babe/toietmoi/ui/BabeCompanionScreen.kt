package org.babe.toietmoi.ui

import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilterChipDefaults
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import org.babe.toietmoi.data.BabeApiClient
import org.babe.toietmoi.data.ConnectionConfig
import org.babe.toietmoi.data.DesktopState

private val PlumBg = Color(0xFF1D1623)
private val PlumCard = Color(0xFF281F30)
private val PlumBorder = Color(0xFF4B3A54)
private val RoseAccent = Color(0xFFEAB5CA)
private val RoseTextDark = Color(0xFF231826)
private val TextPrimary = Color(0xFFFAF5F7)
private val TextMuted = Color(0xFFBBAAB4)

@Composable
fun BabeCompanionScreen() {
    val context = LocalContext.current
    val api = remember { BabeApiClient(context) }
    val scope = rememberCoroutineScope()

    var selectedTab by remember { mutableIntStateOf(0) }
    var serverUrl by remember { mutableStateOf(api.loadConfig().serverUrl) }
    var pairingCode by remember { mutableStateOf(api.loadConfig().pairingCode) }
    var isConnected by remember { mutableStateOf(false) }
    var statusBanner by remember { mutableStateOf("") }
    var isBusy by remember { mutableStateOf(false) }
    var desktopState by remember { mutableStateOf<DesktopState?>(null) }

    // Onglet Mot du matin
    var messageBody by remember { mutableStateOf("") }
    var deliverImmediately by remember { mutableStateOf(true) }
    var scheduledTime by remember { mutableStateOf("07:30") }

    // Onglet Photo souvenir
    var pickedPhotoUri by remember { mutableStateOf<Uri?>(null) }
    var photoCaption by remember { mutableStateOf("") }
    var setAsFavorite by remember { mutableStateOf(false) }

    val photoPicker = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.PickVisualMedia()
    ) { uri ->
        if (uri != null) {
            pickedPhotoUri = uri
            statusBanner = "Photo prête à être envoyée sur le bureau."
        }
    }

    LaunchedEffect(Unit) {
        if (serverUrl.isNotBlank()) {
            val res = api.fetchState(ConnectionConfig(serverUrl, pairingCode))
            res.onSuccess {
                desktopState = it
                isConnected = true
            }
        } else {
            selectedTab = 2 // Ouvre l'onglet Connexion au premier lancement
        }
    }

    Scaffold(
        containerColor = PlumBg
    ) { innerPadding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .background(PlumBg)
                .padding(innerPadding)
                .padding(horizontal = 20.dp, vertical = 16.dp)
                .verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            // En-tête
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(
                    text = "TOI & MOI  ·  COMPAGNON",
                    color = RoseAccent,
                    fontSize = 11.sp,
                    fontWeight = FontWeight.SemiBold,
                    letterSpacing = 1.6.sp
                )
                Text(
                    text = "Notre petit univers",
                    color = TextPrimary,
                    fontSize = 28.sp,
                    fontWeight = FontWeight.Bold
                )
                Text(
                    text = if (isConnected) "Relié au bureau KDE ✓" else "Non relié — configure la connexion ci-dessous",
                    color = if (isConnected) Color(0xFFA3D9B8) else TextMuted,
                    fontSize = 13.sp
                )
            }

            // Sélecteur d'onglets
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                listOf("Mot du matin", "Photo", "Connexion").forEachIndexed { idx, label ->
                    FilterChip(
                        selected = selectedTab == idx,
                        onClick = { selectedTab = idx },
                        label = { Text(label, fontSize = 13.sp) },
                        colors = FilterChipDefaults.filterChipColors(
                            selectedContainerColor = RoseAccent,
                            selectedLabelColor = RoseTextDark,
                            containerColor = PlumCard,
                            labelColor = TextPrimary
                        )
                    )
                }
            }

            if (statusBanner.isNotBlank()) {
                Card(
                    colors = CardDefaults.cardColors(containerColor = Color(0xFF34273D)),
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Text(
                        text = statusBanner,
                        color = TextPrimary,
                        fontSize = 13.sp,
                        modifier = Modifier.padding(14.dp)
                    )
                }
            }

            when (selectedTab) {
                0 -> {
                    // ONGLET 1 : MOT DU MATIN
                    Card(
                        colors = CardDefaults.cardColors(containerColor = PlumCard),
                        shape = RoundedCornerShape(20.dp),
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Column(
                            modifier = Modifier.padding(18.dp),
                            verticalArrangement = Arrangement.spacedBy(12.dp)
                        ) {
                            Text("Écrire un mot doux", color = TextPrimary, fontSize = 18.sp, fontWeight = FontWeight.SemiBold)
                            OutlinedTextField(
                                value = messageBody,
                                onValueChange = { messageBody = it },
                                label = { Text("Ton message pour son bureau") },
                                minLines = 4,
                                modifier = Modifier.fillMaxWidth(),
                                colors = textFieldColors()
                            )

                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.SpaceBetween
                            ) {
                                Text("Afficher immédiatement", color = TextPrimary, fontSize = 14.sp)
                                Switch(
                                    checked = deliverImmediately,
                                    onCheckedChange = { deliverImmediately = it },
                                    colors = SwitchDefaults.colors(checkedThumbColor = RoseTextDark, checkedTrackColor = RoseAccent)
                                )
                            }

                            if (!deliverImmediately) {
                                OutlinedTextField(
                                    value = scheduledTime,
                                    onValueChange = { scheduledTime = it },
                                    label = { Text("Heure programmée (ex: 07:30)") },
                                    singleLine = true,
                                    modifier = Modifier.fillMaxWidth(),
                                    colors = textFieldColors()
                                )
                            }

                            Button(
                                onClick = {
                                    if (messageBody.isBlank()) {
                                        statusBanner = "Écris d'abord un petit mot."
                                        return@Button
                                    }
                                    scope.launch {
                                        isBusy = true
                                        val cfg = ConnectionConfig(serverUrl, pairingCode)
                                        val res = api.sendMorningMessage(cfg, messageBody, scheduledTime, deliverImmediately)
                                        res.onSuccess {
                                            statusBanner = "Message envoyé sur son bureau KDE ♡"
                                            messageBody = ""
                                            api.fetchState(cfg).onSuccess { desktopState = it }
                                        }.onFailure {
                                            statusBanner = "Erreur : ${it.message}"
                                        }
                                        isBusy = false
                                    }
                                },
                                enabled = !isBusy,
                                colors = ButtonDefaults.buttonColors(containerColor = RoseAccent, contentColor = RoseTextDark),
                                shape = RoundedCornerShape(14.dp),
                                modifier = Modifier.fillMaxWidth().height(48.dp)
                            ) {
                                if (isBusy) {
                                    CircularProgressIndicator(color = RoseTextDark, strokeWidth = 2.dp)
                                } else {
                                    Text("Envoyer sur son bureau ♡", fontWeight = FontWeight.SemiBold)
                                }
                            }
                        }
                    }

                    desktopState?.takeIf { it.latestBody.isNotBlank() }?.let { st ->
                        Card(
                            colors = CardDefaults.cardColors(containerColor = PlumCard),
                            shape = RoundedCornerShape(18.dp),
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                Text("Actuellement affiché (${st.latestBadge})", color = RoseAccent, fontSize = 12.sp)
                                Text("« ${st.latestBody} »", color = TextPrimary, fontSize = 15.sp)
                            }
                        }
                    }
                }

                1 -> {
                    // ONGLET 2 : PHOTO SOUVENIR (J2 · ELLE)
                    Card(
                        colors = CardDefaults.cardColors(containerColor = PlumCard),
                        shape = RoundedCornerShape(20.dp),
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Column(
                            modifier = Modifier.padding(18.dp),
                            verticalArrangement = Arrangement.spacedBy(12.dp)
                        ) {
                            Text("Envoyer une photo souvenir", color = TextPrimary, fontSize = 18.sp, fontWeight = FontWeight.SemiBold)
                            Text(
                                text = "La photo sera automatiquement classée en J2 · Elle dans son cadre photo et disponible pour le fond d'écran.",
                                color = TextMuted,
                                fontSize = 13.sp
                            )

                            OutlinedButton(
                                onClick = {
                                    photoPicker.launch(
                                        PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)
                                    )
                                },
                                shape = RoundedCornerShape(14.dp),
                                modifier = Modifier.fillMaxWidth()
                            ) {
                                Text(
                                    text = if (pickedPhotoUri != null) "Changer de photo ✓" else "Choisir une photo dans la galerie",
                                    color = RoseAccent
                                )
                            }

                            OutlinedTextField(
                                value = photoCaption,
                                onValueChange = { photoCaption = it },
                                label = { Text("Légende (optionnel)") },
                                singleLine = true,
                                modifier = Modifier.fillMaxWidth(),
                                colors = textFieldColors()
                            )

                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.SpaceBetween
                            ) {
                                Text("Définir comme photo préférée", color = TextPrimary, fontSize = 14.sp)
                                Switch(
                                    checked = setAsFavorite,
                                    onCheckedChange = { setAsFavorite = it },
                                    colors = SwitchDefaults.colors(checkedThumbColor = RoseTextDark, checkedTrackColor = RoseAccent)
                                )
                            }

                            Button(
                                onClick = {
                                    val uri = pickedPhotoUri
                                    if (uri == null) {
                                        statusBanner = "Choisis d'abord une photo."
                                        return@Button
                                    }
                                    scope.launch {
                                        isBusy = true
                                        val bytes = context.contentResolver.openInputStream(uri)?.use { it.readBytes() }
                                        val mime = context.contentResolver.getType(uri) ?: "image/jpeg"
                                        if (bytes == null || bytes.isEmpty()) {
                                            statusBanner = "Impossible de lire la photo sélectionnée."
                                        } else {
                                            val cfg = ConnectionConfig(serverUrl, pairingCode)
                                            val res = api.uploadPhoto(cfg, bytes, mime, photoCaption, setAsFavorite)
                                            res.onSuccess {
                                                statusBanner = "Photo envoyée sur son bureau KDE ♡"
                                                pickedPhotoUri = null
                                                photoCaption = ""
                                            }.onFailure {
                                                statusBanner = "Erreur : ${it.message}"
                                            }
                                        }
                                        isBusy = false
                                    }
                                },
                                enabled = !isBusy && pickedPhotoUri != null,
                                colors = ButtonDefaults.buttonColors(containerColor = RoseAccent, contentColor = RoseTextDark),
                                shape = RoundedCornerShape(14.dp),
                                modifier = Modifier.fillMaxWidth().height(48.dp)
                            ) {
                                Text("Envoyer la photo ♡", fontWeight = FontWeight.SemiBold)
                            }
                        }
                    }
                }

                2 -> {
                    // ONGLET 3 : CONNEXION AU PC KDE
                    Card(
                        colors = CardDefaults.cardColors(containerColor = PlumCard),
                        shape = RoundedCornerShape(20.dp),
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Column(
                            modifier = Modifier.padding(18.dp),
                            verticalArrangement = Arrangement.spacedBy(12.dp)
                        ) {
                            Text("Relier au PC KDE", color = TextPrimary, fontSize = 18.sp, fontWeight = FontWeight.SemiBold)
                            Text(
                                text = "Colle le lien d'invitation copié depuis « Relier nos appareils » sur le PC (Wi-Fi local, Tunnel HTTPS ou Tailscale).",
                                color = TextMuted,
                                fontSize = 13.sp
                            )

                            OutlinedTextField(
                                value = serverUrl,
                                onValueChange = { raw ->
                                    if (raw.contains("?pair=") || raw.contains("?code=")) {
                                        val parsed = api.parseInviteLink(raw, pairingCode)
                                        serverUrl = parsed.serverUrl
                                        pairingCode = parsed.pairingCode
                                    } else {
                                        serverUrl = raw
                                    }
                                },
                                label = { Text("URL du PC ou lien d'invitation") },
                                placeholder = { Text("https://mon-pc.exemple.com ou http://192.168.x.x:8765") },
                                singleLine = true,
                                modifier = Modifier.fillMaxWidth(),
                                colors = textFieldColors()
                            )

                            OutlinedTextField(
                                value = pairingCode,
                                onValueChange = { pairingCode = it },
                                label = { Text("Code secret couple") },
                                singleLine = true,
                                modifier = Modifier.fillMaxWidth(),
                                colors = textFieldColors()
                            )

                            Button(
                                onClick = {
                                    scope.launch {
                                        isBusy = true
                                        val parsed = api.parseInviteLink(serverUrl, pairingCode)
                                        serverUrl = parsed.serverUrl
                                        pairingCode = parsed.pairingCode
                                        api.saveConfig(parsed)
                                        val res = api.fetchState(parsed)
                                        res.onSuccess {
                                            desktopState = it
                                            isConnected = true
                                            statusBanner = "Connecté au bureau KDE (${it.messageCount} messages, ${it.photoCount} photos) ✓"
                                            selectedTab = 0
                                        }.onFailure {
                                            isConnected = false
                                            statusBanner = "Connexion impossible : ${it.message}"
                                        }
                                        isBusy = false
                                    }
                                },
                                enabled = !isBusy,
                                colors = ButtonDefaults.buttonColors(containerColor = RoseAccent, contentColor = RoseTextDark),
                                shape = RoundedCornerShape(14.dp),
                                modifier = Modifier.fillMaxWidth().height(48.dp)
                            ) {
                                Text("Tester & relier", fontWeight = FontWeight.SemiBold)
                            }
                        }
                    }
                }
            }

            Spacer(modifier = Modifier.height(12.dp))
        }
    }
}

@Composable
private fun textFieldColors() = OutlinedTextFieldDefaults.colors(
    focusedBorderColor = RoseAccent,
    unfocusedBorderColor = PlumBorder,
    focusedLabelColor = RoseAccent,
    unfocusedLabelColor = TextMuted,
    focusedTextColor = TextPrimary,
    unfocusedTextColor = TextPrimary,
    cursorColor = RoseAccent
)
