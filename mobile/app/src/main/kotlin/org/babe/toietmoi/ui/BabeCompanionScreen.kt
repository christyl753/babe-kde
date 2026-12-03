package org.babe.toietmoi.ui

import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.AnimatedContent
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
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
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import com.google.mlkit.vision.barcode.common.Barcode
import com.google.mlkit.vision.codescanner.GmsBarcodeScannerOptions
import com.google.mlkit.vision.codescanner.GmsBarcodeScanning
import org.babe.toietmoi.data.AppIconManager
import org.babe.toietmoi.data.AppIconStyle
import org.babe.toietmoi.data.BabeApiClient
import org.babe.toietmoi.data.ConnectionConfig
import org.babe.toietmoi.data.DeliveryChannel
import org.babe.toietmoi.data.DesktopState

private val PlumBg = Color(0xFF1D1623)
private val PlumCard = Color(0xFF281F30)
private val PlumCardSoft = Color(0xFF34273E)
private val PlumBorder = Color(0xFF4D3B56)
private val RoseAccent = Color(0xFFF2B8CC)
private val RoseTextDark = Color(0xFF231826)
private val MintAccent = Color(0xFFA3D9B8)
private val TextPrimary = Color(0xFFFAF5F7)
private val TextMuted = Color(0xFFBBAAB4)

private data class GuideSlide(
    val stepLabel: String,
    val title: String,
    val rows: List<Pair<String, String>>
)

private val CONNECTION_GUIDE_SLIDES = listOf(
    GuideSlide(
        stepLabel = "SLIDE 1 / 3 · SUR LE PC KDE",
        title = "Activez la connexion sur votre bureau",
        rows = listOf(
            "01 · Ouvrir « Relier nos appareils »" to "Dans le widget Le mot de ce matin, choisissez Wi-Fi, Tailscale HTTPS ou Tunnel.",
            "02 · Tailscale HTTPS (Recommandé)" to "Lancez ./scripts/setup-tailscale-babe.sh pour obtenir une URL HTTPS fixe partout.",
            "03 · Copier le lien ou le QR Code" to "Le lien embarque automatiquement l'adresse du PC et votre code secret couple."
        )
    ),
    GuideSlide(
        stepLabel = "SLIDE 2 / 3 · SUR LE TÉLÉPHONE",
        title = "Collez le lien dans cette app",
        rows = listOf(
            "01 · Coller le lien reçu" to "Collez l'URL complète ci-dessous : le serveur et le code se remplissent automatiquement.",
            "02 · Tester & relier" to "Appuyez sur « Tester & relier » pour vérifier la connexion chiffrée HTTPS.",
            "03 · Envoyer un mot doux" to "Votre message ou photo apparaît immédiatement sur le bureau Nobara KDE."
        )
    ),
    GuideSlide(
        stepLabel = "SLIDE 3 / 3 · ICÔNE PERSONNALISÉE",
        title = "Adaptez l'icône sur votre écran d'accueil",
        rows = listOf(
            "♡ · Cœur Rose Poudré" to "Icône signature fidèle au thème KDE Plasma 6.",
            "☾ · Lune Dorée / ★ Étoile / ∞ Nous" to "Changez l'icône du lanceur Android en 1 clic dans l'onglet « Icône »."
        )
    )
)

@Composable
fun BabeCompanionScreen() {
    val context = LocalContext.current
    val api = remember { BabeApiClient(context) }
    val scope = rememberCoroutineScope()

    val initialConfig = remember { api.loadConfig() }
    var selectedTab by remember { mutableIntStateOf(0) }
    var serverUrl by remember { mutableStateOf(initialConfig.serverUrl) }
    var pairingCode by remember { mutableStateOf(initialConfig.pairingCode) }
    var supabaseUrl by remember { mutableStateOf(initialConfig.supabaseUrl) }
    var supabasePublishableKey by remember { mutableStateOf(initialConfig.supabasePublishableKey) }
    var activeIconStyle by remember { mutableStateOf(AppIconManager.currentStyle(context)) }
    var isConnected by remember { mutableStateOf(false) }
    var statusBanner by remember { mutableStateOf("") }
    var isBusy by remember { mutableStateOf(false) }
    var desktopState by remember { mutableStateOf<DesktopState?>(null) }
    var guideSlideIndex by remember { mutableIntStateOf(0) }
    var showManualFields by remember { mutableStateOf(false) }

    fun currentConfig(): ConnectionConfig = ConnectionConfig(
        serverUrl = serverUrl,
        pairingCode = pairingCode,
        supabaseUrl = supabaseUrl,
        supabasePublishableKey = supabasePublishableKey
    )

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
        val cfg = currentConfig()
        if (cfg.serverUrl.isNotBlank() || cfg.hasSupabaseFallback) {
            val res = api.fetchState(cfg)
            res.onSuccess {
                desktopState = it
                isConnected = true
            }
        } else {
            selectedTab = 3 // Ouvre l'onglet Connexion & Aide au premier lancement
        }
    }

    Scaffold(containerColor = PlumBg) { innerPadding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .background(PlumBg)
                .padding(innerPadding)
                .padding(horizontal = 20.dp, vertical = 18.dp)
                .verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            // En-tête affiné avec icône personnalisée active + badge état
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                Box(
                    modifier = Modifier
                        .size(48.dp)
                        .clip(RoundedCornerShape(15.dp))
                        .background(activeIconStyle.accentColor)
                        .clickable { selectedTab = 2 },
                    contentAlignment = Alignment.Center
                ) {
                    Text(
                        text = activeIconStyle.symbol,
                        color = RoseTextDark,
                        fontSize = 22.sp,
                        fontWeight = FontWeight.Bold
                    )
                }

                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text(
                        text = "TOI & MOI · COMPAGNON",
                        color = RoseAccent,
                        fontSize = 10.sp,
                        fontWeight = FontWeight.SemiBold,
                        letterSpacing = 1.5.sp
                    )
                    Text(
                        text = "Notre petit univers",
                        color = TextPrimary,
                        fontSize = 23.sp,
                        fontFamily = FontFamily.Serif,
                        fontWeight = FontWeight.Medium
                    )
                }

                Surface(
                    shape = RoundedCornerShape(999.dp),
                    color = if (isConnected) MintAccent.copy(alpha = 0.16f) else PlumCard,
                    border = BorderStroke(
                        1.dp,
                        if (isConnected) MintAccent.copy(alpha = 0.55f) else PlumBorder
                    )
                ) {
                    Text(
                        text = if (isConnected) "● Relié" else "○ À relier",
                        color = if (isConnected) MintAccent else TextMuted,
                        fontSize = 11.sp,
                        fontWeight = FontWeight.SemiBold,
                        modifier = Modifier.padding(horizontal = 11.dp, vertical = 6.dp)
                    )
                }
            }

            // Barre d'onglets fluide en pilules arrondies (4 onglets : Mot / Photo / Icône / Connexion & Aide)
            Surface(
                shape = RoundedCornerShape(16.dp),
                color = PlumCard,
                border = BorderStroke(1.dp, PlumBorder.copy(alpha = 0.7f)),
                modifier = Modifier.fillMaxWidth()
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(4.dp),
                    horizontalArrangement = Arrangement.spacedBy(4.dp)
                ) {
                    listOf("Mot", "Photo", "Icône", "Lien & Aide").forEachIndexed { idx, label ->
                        val active = selectedTab == idx
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .clip(RoundedCornerShape(12.dp))
                                .background(if (active) RoseAccent else Color.Transparent)
                                .clickable { selectedTab = idx }
                                .padding(vertical = 10.dp),
                            contentAlignment = Alignment.Center
                        ) {
                            Text(
                                text = label,
                                color = if (active) RoseTextDark else TextMuted,
                                fontSize = 12.sp,
                                fontWeight = if (active) FontWeight.SemiBold else FontWeight.Medium
                            )
                        }
                    }
                }
            }

            if (statusBanner.isNotBlank()) {
                Card(
                    colors = CardDefaults.cardColors(containerColor = PlumCardSoft),
                    border = BorderStroke(1.dp, RoseAccent.copy(alpha = 0.45f)),
                    shape = RoundedCornerShape(16.dp),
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

            AnimatedContent(targetState = selectedTab, label = "tabTransition") { tab ->
                when (tab) {
                    0 -> {
                        // ONGLET 1 : MOT DU MATIN
                        Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
                            Card(
                                colors = CardDefaults.cardColors(containerColor = PlumCard),
                                border = BorderStroke(1.dp, PlumBorder.copy(alpha = 0.65f)),
                                shape = RoundedCornerShape(24.dp),
                                modifier = Modifier.fillMaxWidth()
                            ) {
                                Column(
                                    modifier = Modifier.padding(20.dp),
                                    verticalArrangement = Arrangement.spacedBy(14.dp)
                                ) {
                                    Text(
                                        "Écrire le mot de ce matin",
                                        color = TextPrimary,
                                        fontSize = 20.sp,
                                        fontFamily = FontFamily.Serif
                                    )
                                    OutlinedTextField(
                                        value = messageBody,
                                        onValueChange = { messageBody = it },
                                        label = { Text("Ton message pour son bureau") },
                                        minLines = 4,
                                        shape = RoundedCornerShape(16.dp),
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
                                            colors = SwitchDefaults.colors(
                                                checkedThumbColor = RoseTextDark,
                                                checkedTrackColor = RoseAccent
                                            )
                                        )
                                    }

                                    if (!deliverImmediately) {
                                        OutlinedTextField(
                                            value = scheduledTime,
                                            onValueChange = { scheduledTime = it },
                                            label = { Text("Heure programmée (ex: 07:30)") },
                                            singleLine = true,
                                            shape = RoundedCornerShape(14.dp),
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
                                                val cfg = currentConfig()
                                                val res = api.sendMorningMessage(
                                                    cfg,
                                                    messageBody,
                                                    scheduledTime,
                                                    deliverImmediately
                                                )
                                                res.onSuccess { channel ->
                                                    statusBanner = if (channel == DeliveryChannel.SUPABASE_CLOUD) {
                                                        "PC en veille : mot déposé sur le Cloud 24h/24 (livré au réveil) ♡"
                                                    } else {
                                                        "Message envoyé sur son bureau KDE ♡"
                                                    }
                                                    messageBody = ""
                                                    api.fetchState(cfg).onSuccess { desktopState = it }
                                                }.onFailure {
                                                    statusBanner = "Erreur : ${it.message}"
                                                }
                                                isBusy = false
                                            }
                                        },
                                        enabled = !isBusy,
                                        colors = ButtonDefaults.buttonColors(
                                            containerColor = RoseAccent,
                                            contentColor = RoseTextDark
                                        ),
                                        shape = RoundedCornerShape(15.dp),
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .height(50.dp)
                                    ) {
                                        if (isBusy) {
                                            CircularProgressIndicator(
                                                color = RoseTextDark,
                                                strokeWidth = 2.dp,
                                                modifier = Modifier.size(20.dp)
                                            )
                                        } else {
                                            Text("Envoyer sur son bureau KDE ♡", fontWeight = FontWeight.SemiBold)
                                        }
                                    }
                                }
                            }

                            desktopState?.takeIf { it.latestBody.isNotBlank() }?.let { st ->
                                Card(
                                    colors = CardDefaults.cardColors(containerColor = PlumCard),
                                    border = BorderStroke(1.dp, PlumBorder.copy(alpha = 0.5f)),
                                    shape = RoundedCornerShape(20.dp),
                                    modifier = Modifier.fillMaxWidth()
                                ) {
                                    Column(
                                        modifier = Modifier.padding(18.dp),
                                        verticalArrangement = Arrangement.spacedBy(6.dp)
                                    ) {
                                        Text(
                                            "Actuellement affiché (${st.latestBadge})",
                                            color = RoseAccent,
                                            fontSize = 12.sp
                                        )
                                        Text(
                                            "« ${st.latestBody} »",
                                            color = TextPrimary,
                                            fontSize = 16.sp,
                                            fontFamily = FontFamily.Serif
                                        )
                                    }
                                }
                            }
                        }
                    }

                    1 -> {
                        // ONGLET 2 : PHOTO SOUVENIR (J2 · ELLE)
                        Card(
                            colors = CardDefaults.cardColors(containerColor = PlumCard),
                            border = BorderStroke(1.dp, PlumBorder.copy(alpha = 0.65f)),
                            shape = RoundedCornerShape(24.dp),
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Column(
                                modifier = Modifier.padding(20.dp),
                                verticalArrangement = Arrangement.spacedBy(14.dp)
                            ) {
                                Text(
                                    "Envoyer une photo souvenir",
                                    color = TextPrimary,
                                    fontSize = 20.sp,
                                    fontFamily = FontFamily.Serif
                                )
                                Text(
                                    text = "La photo est redimensionnée automatiquement et classée en J2 · Elle dans son cadre photo.",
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
                                    border = BorderStroke(1.dp, RoseAccent.copy(alpha = 0.6f)),
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .height(48.dp)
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
                                    shape = RoundedCornerShape(14.dp),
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
                                        colors = SwitchDefaults.colors(
                                            checkedThumbColor = RoseTextDark,
                                            checkedTrackColor = RoseAccent
                                        )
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
                                            val cfg = currentConfig()
                                            val res = api.uploadPhotoFromUri(
                                                context,
                                                cfg,
                                                uri,
                                                photoCaption,
                                                setAsFavorite
                                            )
                                            res.onSuccess { channel ->
                                                statusBanner = if (channel == DeliveryChannel.SUPABASE_CLOUD) {
                                                    "PC en veille : photo déposée sur le Cloud 24h/24 (livrée au réveil) ♡"
                                                } else {
                                                    "Photo envoyée sur son bureau KDE ♡"
                                                }
                                                pickedPhotoUri = null
                                                photoCaption = ""
                                            }.onFailure {
                                                statusBanner = "Erreur : ${it.message}"
                                            }
                                            isBusy = false
                                        }
                                    },
                                    enabled = !isBusy && pickedPhotoUri != null,
                                    colors = ButtonDefaults.buttonColors(
                                        containerColor = RoseAccent,
                                        contentColor = RoseTextDark
                                    ),
                                    shape = RoundedCornerShape(15.dp),
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .height(50.dp)
                                ) {
                                    Text("Envoyer la photo ♡", fontWeight = FontWeight.SemiBold)
                                }
                            }
                        }
                    }

                    2 -> {
                        // ONGLET 3 : ICÔNE PERSONNALISÉE DE L'APPLICATION ANDROID
                        Card(
                            colors = CardDefaults.cardColors(containerColor = PlumCard),
                            border = BorderStroke(1.dp, PlumBorder.copy(alpha = 0.65f)),
                            shape = RoundedCornerShape(24.dp),
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Column(
                                modifier = Modifier.padding(20.dp),
                                verticalArrangement = Arrangement.spacedBy(14.dp)
                            ) {
                                Text(
                                    "Icône personnalisée",
                                    color = TextPrimary,
                                    fontSize = 20.sp,
                                    fontFamily = FontFamily.Serif
                                )
                                Text(
                                    text = "Choisis l'icône affichée sur l'écran d'accueil du téléphone. Le changement s'applique directement au lanceur Android.",
                                    color = TextMuted,
                                    fontSize = 13.sp
                                )

                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.spacedBy(10.dp)
                                ) {
                                    AppIconStyle.entries.forEach { style ->
                                        val selected = activeIconStyle == style
                                        Column(
                                            modifier = Modifier
                                                .weight(1f)
                                                .clip(RoundedCornerShape(18.dp))
                                                .background(if (selected) PlumCardSoft else PlumBg)
                                                .border(
                                                    width = if (selected) 2.dp else 1.dp,
                                                    color = if (selected) style.accentColor else PlumBorder,
                                                    shape = RoundedCornerShape(18.dp)
                                                )
                                                .clickable {
                                                    AppIconManager.applyIconStyle(context, style)
                                                    activeIconStyle = style
                                                    statusBanner = "Icône « ${style.label} » activée sur ton écran d'accueil ✓"
                                                }
                                                .padding(vertical = 14.dp, horizontal = 6.dp),
                                            horizontalAlignment = Alignment.CenterHorizontally,
                                            verticalArrangement = Arrangement.spacedBy(8.dp)
                                        ) {
                                            Box(
                                                modifier = Modifier
                                                    .size(44.dp)
                                                    .clip(RoundedCornerShape(13.dp))
                                                    .background(
                                                        if (selected) style.accentColor
                                                        else style.accentColor.copy(alpha = 0.18f)
                                                    ),
                                                contentAlignment = Alignment.Center
                                            ) {
                                                Text(
                                                    text = style.symbol,
                                                    color = if (selected) RoseTextDark else style.accentColor,
                                                    fontSize = 20.sp,
                                                    fontWeight = FontWeight.Bold
                                                )
                                            }
                                            Text(
                                                text = style.label,
                                                color = if (selected) TextPrimary else TextMuted,
                                                fontSize = 11.sp,
                                                fontWeight = if (selected) FontWeight.SemiBold else FontWeight.Normal
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }

                    else -> {
                        // ONGLET 4 : CONNEXION + SLIDES & RANGÉES D'AIDE VISUELLE
                        Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
                            // Carrousel de slides d'aide illustrés
                            val slide = CONNECTION_GUIDE_SLIDES[guideSlideIndex]
                            Card(
                                colors = CardDefaults.cardColors(containerColor = PlumCard),
                                border = BorderStroke(1.dp, PlumBorder.copy(alpha = 0.65f)),
                                shape = RoundedCornerShape(24.dp),
                                modifier = Modifier.fillMaxWidth()
                            ) {
                                Column(
                                    modifier = Modifier.padding(18.dp),
                                    verticalArrangement = Arrangement.spacedBy(10.dp)
                                ) {
                                    Row(
                                        modifier = Modifier.fillMaxWidth(),
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.SpaceBetween
                                    ) {
                                        Text(
                                            text = slide.stepLabel,
                                            color = RoseAccent,
                                            fontSize = 10.sp,
                                            fontWeight = FontWeight.SemiBold,
                                            letterSpacing = 1.2.sp
                                        )
                                        Row(horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                                            CONNECTION_GUIDE_SLIDES.indices.forEach { i ->
                                                Box(
                                                    modifier = Modifier
                                                        .height(6.dp)
                                                        .width(if (i == guideSlideIndex) 18.dp else 6.dp)
                                                        .clip(CircleShape)
                                                        .background(
                                                            if (i == guideSlideIndex) RoseAccent else PlumBorder
                                                        )
                                                        .clickable { guideSlideIndex = i }
                                                )
                                            }
                                        }
                                    }

                                    Text(
                                        text = slide.title,
                                        color = TextPrimary,
                                        fontSize = 18.sp,
                                        fontFamily = FontFamily.Serif
                                    )

                                    slide.rows.forEach { (rowTitle, rowDesc) ->
                                        Surface(
                                            shape = RoundedCornerShape(14.dp),
                                            color = PlumBg,
                                            border = BorderStroke(1.dp, PlumBorder.copy(alpha = 0.55f)),
                                            modifier = Modifier.fillMaxWidth()
                                        ) {
                                            Column(
                                                modifier = Modifier.padding(12.dp),
                                                verticalArrangement = Arrangement.spacedBy(3.dp)
                                            ) {
                                                Text(
                                                    text = rowTitle,
                                                    color = RoseAccent,
                                                    fontSize = 12.sp,
                                                    fontWeight = FontWeight.SemiBold
                                                )
                                                Text(
                                                    text = rowDesc,
                                                    color = TextMuted,
                                                    fontSize = 12.sp
                                                )
                                            }
                                        }
                                    }

                                    Row(
                                        modifier = Modifier.fillMaxWidth(),
                                        horizontalArrangement = Arrangement.SpaceBetween
                                    ) {
                                        OutlinedButton(
                                            onClick = { guideSlideIndex = (guideSlideIndex - 1).coerceAtLeast(0) },
                                            enabled = guideSlideIndex > 0,
                                            shape = RoundedCornerShape(12.dp)
                                        ) {
                                            Text("← Précédent", color = TextPrimary, fontSize = 12.sp)
                                        }
                                        Button(
                                            onClick = {
                                                guideSlideIndex = (guideSlideIndex + 1) % CONNECTION_GUIDE_SLIDES.size
                                            },
                                            colors = ButtonDefaults.buttonColors(
                                                containerColor = PlumCardSoft,
                                                contentColor = RoseAccent
                                            ),
                                            shape = RoundedCornerShape(12.dp)
                                        ) {
                                            Text("Slide suivant →", fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                                        }
                                    }
                                }
                            }

                            // Formulaire de liaison
                            Card(
                                colors = CardDefaults.cardColors(containerColor = PlumCard),
                                border = BorderStroke(1.dp, PlumBorder.copy(alpha = 0.65f)),
                                shape = RoundedCornerShape(24.dp),
                                modifier = Modifier.fillMaxWidth()
                            ) {
                                Column(
                                    modifier = Modifier.padding(20.dp),
                                    verticalArrangement = Arrangement.spacedBy(12.dp)
                                ) {
                                    Text(
                                        "Relier au PC en 1 geste",
                                        color = TextPrimary,
                                        fontSize = 20.sp,
                                        fontFamily = FontFamily.Serif
                                    )

                                    Text(
                                        text = "Une seule fois suffit : scanne le QR Code sur son écran (aucune autre app à installer) et ton téléphone restera relié automatiquement.",
                                        color = TextMuted,
                                        fontSize = 13.sp
                                    )

                                    // Bouton principal 1-tap : Scanner le QR Code du PC (sauvegardé à vie)
                                    Button(
                                        onClick = {
                                            val options = GmsBarcodeScannerOptions.Builder()
                                                .setBarcodeFormats(Barcode.FORMAT_QR_CODE)
                                                .enableAutoZoom()
                                                .build()
                                            val scanner = GmsBarcodeScanning.getClient(context, options)
                                            scanner.startScan()
                                                .addOnSuccessListener { barcode ->
                                                    val raw = barcode.rawValue?.trim().orEmpty()
                                                    if (raw.isNotEmpty()) {
                                                        val parsed = api.parseInviteLink(
                                                            raw,
                                                            pairingCode,
                                                            supabaseUrl,
                                                            supabasePublishableKey
                                                        )
                                                        serverUrl = parsed.serverUrl
                                                        pairingCode = parsed.pairingCode
                                                        supabaseUrl = parsed.supabaseUrl
                                                        supabasePublishableKey = parsed.supabasePublishableKey
                                                        api.saveConfig(parsed)
                                                        scope.launch {
                                                            isBusy = true
                                                            val res = api.fetchState(parsed)
                                                            res.onSuccess {
                                                                desktopState = it
                                                                isConnected = true
                                                                statusBanner = if (it.isCloudFallback) {
                                                                    "Relié en mode Cloud 24h/24 (PC en veille) ♡"
                                                                } else if (parsed.hasSupabaseFallback) {
                                                                    "C'est prêt ! Relié au PC + Cloud 24h/24 ♡"
                                                                } else {
                                                                    "C'est prêt ! Ton téléphone est relié à son bureau ♡"
                                                                }
                                                                selectedTab = 0
                                                            }.onFailure { err ->
                                                                isConnected = false
                                                                showManualFields = true
                                                                statusBanner = "QR scanné (${parsed.serverUrl}), mais connexion impossible : ${err.message}"
                                                            }
                                                            isBusy = false
                                                        }
                                                    } else {
                                                        statusBanner = "QR Code vide ou illisible."
                                                    }
                                                }
                                                .addOnFailureListener { err ->
                                                    showManualFields = true
                                                    statusBanner = "Scanner indisponible (${err.message}). Colle le lien ci-dessous."
                                                }
                                        },
                                        enabled = !isBusy,
                                        colors = ButtonDefaults.buttonColors(
                                            containerColor = RoseAccent,
                                            contentColor = RoseTextDark
                                        ),
                                        shape = RoundedCornerShape(15.dp),
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .height(52.dp)
                                    ) {
                                        Text(
                                            text = "📷  Scanner le QR Code du PC",
                                            fontWeight = FontWeight.SemiBold,
                                            fontSize = 15.sp
                                        )
                                    }

                                    OutlinedButton(
                                        onClick = { showManualFields = !showManualFields },
                                        border = BorderStroke(1.dp, PlumBorder),
                                        shape = RoundedCornerShape(13.dp),
                                        modifier = Modifier.fillMaxWidth()
                                    ) {
                                        Text(
                                            text = if (showManualFields) "Masquer la saisie manuelle" else "Ou coller un lien d'invitation reçu par message",
                                            color = TextMuted,
                                            fontSize = 12.sp
                                        )
                                    }

                                    if (showManualFields || serverUrl.isNotBlank() || supabaseUrl.isNotBlank()) {
                                        OutlinedTextField(
                                            value = serverUrl,
                                            onValueChange = { raw ->
                                                if (raw.contains("?pair=") || raw.contains("?code=")) {
                                                    val parsed = api.parseInviteLink(
                                                        raw,
                                                        pairingCode,
                                                        supabaseUrl,
                                                        supabasePublishableKey
                                                    )
                                                    serverUrl = parsed.serverUrl
                                                    pairingCode = parsed.pairingCode
                                                    supabaseUrl = parsed.supabaseUrl
                                                    supabasePublishableKey = parsed.supabasePublishableKey
                                                } else {
                                                    serverUrl = raw
                                                }
                                            },
                                            label = { Text("URL du PC (Tailscale) ou lien d'invitation") },
                                            placeholder = { Text("https://mon-pc.tailXXXX.ts.net") },
                                            singleLine = true,
                                            shape = RoundedCornerShape(14.dp),
                                            modifier = Modifier.fillMaxWidth(),
                                            colors = textFieldColors()
                                        )

                                        OutlinedTextField(
                                            value = pairingCode,
                                            onValueChange = { pairingCode = it },
                                            label = { Text("Code secret couple") },
                                            singleLine = true,
                                            shape = RoundedCornerShape(14.dp),
                                            modifier = Modifier.fillMaxWidth(),
                                            colors = textFieldColors()
                                        )

                                        OutlinedTextField(
                                            value = supabaseUrl,
                                            onValueChange = { supabaseUrl = it },
                                            label = { Text("Cloud 24h/24 Supabase URL (optionnel)") },
                                            placeholder = { Text("https://xxxx.supabase.co") },
                                            singleLine = true,
                                            shape = RoundedCornerShape(14.dp),
                                            modifier = Modifier.fillMaxWidth(),
                                            colors = textFieldColors()
                                        )

                                        OutlinedTextField(
                                            value = supabasePublishableKey,
                                            onValueChange = { supabasePublishableKey = it },
                                            label = { Text("Clé publishable Supabase (optionnel)") },
                                            placeholder = { Text("sb_publishable_...") },
                                            singleLine = true,
                                            shape = RoundedCornerShape(14.dp),
                                            modifier = Modifier.fillMaxWidth(),
                                            colors = textFieldColors()
                                        )

                                        Button(
                                            onClick = {
                                                scope.launch {
                                                    isBusy = true
                                                    val parsed = api.parseInviteLink(
                                                        serverUrl,
                                                        pairingCode,
                                                        supabaseUrl,
                                                        supabasePublishableKey
                                                    )
                                                    serverUrl = parsed.serverUrl
                                                    pairingCode = parsed.pairingCode
                                                    supabaseUrl = parsed.supabaseUrl
                                                    supabasePublishableKey = parsed.supabasePublishableKey
                                                    api.saveConfig(parsed)
                                                    val res = api.fetchState(parsed)
                                                    res.onSuccess {
                                                        desktopState = it
                                                        isConnected = true
                                                        statusBanner = if (it.isCloudFallback) {
                                                            "Connecté au Cloud 24h/24 (PC en veille) ✓"
                                                        } else {
                                                            "Connecté au bureau KDE (${it.messageCount} messages, ${it.photoCount} photos) ✓"
                                                        }
                                                        selectedTab = 0
                                                    }.onFailure {
                                                        isConnected = false
                                                        statusBanner = "Connexion impossible : ${it.message}"
                                                    }
                                                    isBusy = false
                                                }
                                            },
                                            enabled = !isBusy,
                                            colors = ButtonDefaults.buttonColors(
                                                containerColor = PlumCardSoft,
                                                contentColor = RoseAccent
                                            ),
                                            shape = RoundedCornerShape(15.dp),
                                            modifier = Modifier
                                                .fillMaxWidth()
                                                .height(48.dp)
                                        ) {
                                            Text("Tester & relier", fontWeight = FontWeight.SemiBold)
                                        }
                                    }
                                }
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
