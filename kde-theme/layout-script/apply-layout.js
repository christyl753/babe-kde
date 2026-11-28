// =============================================================================
// Script KDE Plasma 6 — Mise en page exacte "Toi & moi · Notre petit univers"
// Nettoie les anciens widgets/panneaux, configure le fond d'écran, place les
// 4 widgets du Bureau 01 sur grille 16px fidèle à la Maquette 03, et crée le
// dock inférieur flottant avec ouverture du menu via la touche Windows (Meta).
// =============================================================================

function snap16(val) {
    return Math.max(16, Math.round(val / 16) * 16);
}

var wallpaperSvg = "file://" + userDataPath("data") + "/../wallpapers/NotrePetitUnivers/contents/images/3840x2160.png";
var emptyDesktopDir = "file://" + userDataPath("data") + "/../babe-kde/empty-desktop";

// 1. Nettoyage complet des anciens panneaux (retire aussi l'ancien Kickoff et son raccourci Alt+F1)
var existingPanels = panels();
for (var p = 0; p < existingPanels.length; p++) {
    existingPanels[p].remove();
}

// 2. Configuration du bureau principal et placement cadré au pixel près (Maquettes 02 & 03)
var allDesktops = desktopsForActivity(currentActivity());
if (!allDesktops || allDesktops.length === 0) {
    allDesktops = desktops();
}

for (var i = 0; i < allDesktops.length; i++) {
    var d = allDesktops[i];

    // Supprime tous les anciens widgets parasites du bureau (anciennes horloges, notes, etc.)
    var oldWidgets = d.widgets();
    for (var w = 0; w < oldWidgets.length; w++) {
        oldWidgets[w].remove();
    }

    // Fond d'écran velouté prune & masquage propre des icônes du bureau sur Notre espace
    d.wallpaperPlugin = "org.kde.image";
    d.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    d.writeConfig("Image", wallpaperSvg);

    d.currentConfigGroup = ["General"];
    d.writeConfig("url", emptyDesktopDir);
    d.writeConfig("labelMode", 0);

    // Place les 4 widgets uniquement sur l'écran principal
    if (i === 0) {
        var geo = screenGeometry(d.screen);
        var W = geo.width > 0 ? geo.width : 1920;
        var H = geo.height > 0 ? geo.height : 1080;

        var leftX = snap16(W * 0.035);
        var rightEdge = snap16(W * 0.952);
        var headerY = snap16(H * 0.042);
        var headerH = snap16(H * 0.192);
        var headerW = snap16(rightEdge - leftX);

        var cardsTopY = Math.max(headerY + headerH + 16, snap16(H * 0.256));
        var cardsBottomY = snap16(H - 104);
        var cardsTotalH = Math.max(320, cardsBottomY - cardsTopY);

        var leftW = snap16(W * 0.30);
        var morningH = Math.max(256, snap16(cardsTotalH * 0.50));
        var morningY = cardsBottomY - morningH;
        var rightW = snap16(W * 0.256);
        var rightX = snap16(rightEdge - rightW);

        var gapY = 32;
        var musicH = Math.max(96, snap16(cardsTotalH * 0.215));
        var photoH = Math.max(224, cardsTotalH - musicH - gapY);
        var musicY = cardsTopY + photoH + gapY;

        // 1. En-tête éditorial & Horloge ("Un peu de nous, partout." + Grande horloge alignée à droite)
        var headerWidget = d.addWidget("org.babe.toiEtMoi.header", leftX, headerY, headerW, headerH);
        headerWidget.currentConfigGroup = ["Configuration", "General"];
        headerWidget.writeConfig("leftTitle", "Un peu de nous,\npartout.");
        headerWidget.writeConfig("leftKicker", "TOI & MOI  /  NOTRE ESPACE");
        headerWidget.writeConfig("onlyOnFirstDesktop", true);

        // 2. Messages du Matin compact en bas à gauche (laisse le fond d'écran respirer)
        var morningWidget = d.addWidget("org.babe.toiEtMoi.morningmessage", leftX, morningY, leftW, morningH);
        morningWidget.currentConfigGroup = ["Configuration", "General"];
        morningWidget.writeConfig("partnerLabel", "Un message d'elle, rien que pour toi.");
        morningWidget.writeConfig("onlyOnFirstDesktop", true);

        // 3. Cadre Photo ("LE PLUS BEAU DU DÉCOR — Nous, tout simplement.")
        var photoWidget = d.addWidget("org.babe.toiEtMoi.photoframe", rightX, cardsTopY, rightW, photoH);
        photoWidget.currentConfigGroup = ["Configuration", "General"];
        photoWidget.writeConfig("slideshowIntervalSec", 20);
        photoWidget.writeConfig("cardTitle", "Nous, tout simplement.");
        photoWidget.writeConfig("cardSubtitle", "Notre petit coin à nous.");
        photoWidget.writeConfig("onlyOnFirstDesktop", true);

        // 4. Mini-Lecteur Musical ("Votre playlist à deux")
        var musicWidget = d.addWidget("org.babe.toiEtMoi.music", rightX, musicY, rightW, musicH);
        musicWidget.currentConfigGroup = ["Configuration", "General"];
        musicWidget.writeConfig("playerTagline", "Une bande-son pour nous.");
        musicWidget.writeConfig("onlyOnFirstDesktop", true);

        var geomSpec = [
            "Applet-" + headerWidget.id + ":" + leftX + "," + headerY + "," + headerW + "," + headerH + ",0",
            "Applet-" + morningWidget.id + ":" + leftX + "," + morningY + "," + leftW + "," + morningH + ",0",
            "Applet-" + photoWidget.id + ":" + rightX + "," + cardsTopY + "," + rightW + "," + photoH + ",0",
            "Applet-" + musicWidget.id + ":" + rightX + "," + musicY + "," + rightW + "," + musicH + ",0"
        ].join(";") + ";";

        d.currentConfigGroup = [];
        d.writeConfig("ItemGeometries-" + Math.round(W) + "x" + Math.round(H), geomSpec);
        d.writeConfig("ItemGeometriesHorizontal", geomSpec);
    }
}

// 3. Dock flottant inférieur fidèle aux Maquettes 02 & 03 avec VRAIE zone système interactive KDE
var panel = new Panel();
panel.location = "bottom";
panel.height = 50;
panel.floating = true;
panel.alignment = "center";

var pGeo = screenGeometry(panel.screen);
if (pGeo.width > 0) {
    var dockLen = Math.round(pGeo.width * 0.966);
    panel.minimumLength = dockLen;
    panel.maximumLength = dockLen;
}

// Bouton Cœur Rose à gauche + Raccourci Alt+F1 relié à la touche Windows (Meta)
var launcher = panel.addWidget("org.babe.toiEtMoi.launcher");
launcher.globalShortcut = "Alt+F1";

// Barre Dock sur mesure (Raccourcis vectoriels + Sélecteur dynamique des bureaux KWin 01/02/03...)
panel.addWidget("org.babe.toiEtMoi.dock");

// VRAIE zone de notification KDE Plasma 6 avec icônes vectorielles ToiEtMoi (Wi-Fi, Volume, Notifications, Batterie)
var systray = panel.addWidget("org.kde.plasma.systemtray");
systray.currentConfigGroup = ["General"];
systray.writeConfig("iconSpacing", 2);
systray.writeConfig("hiddenItems", [
    "org.kde.plasma.clipboard",
    "org.kde.plasma.devicenotifier",
    "org.kde.plasma.weather",
    "org.kde.plasma.keyboardindicator",
    "org.kde.plasma.keyboardlayout",
    "org.kde.plasma.brightness",
    "org.kde.plasma.manage-inputmethod",
    "org.kde.plasma.mediacontroller",
    "org.kde.plasma.cameraindicator",
    "org.kde.plasma.printmanager",
    "org.kde.kdeconnect",
    "org.kde.kscreen",
    "steam",
    "nobara-sync"
]);
systray.writeConfig("shownItems", [
    "org.kde.plasma.notifications",
    "org.kde.plasma.networkmanagement",
    "org.kde.plasma.volume",
    "org.kde.plasma.battery"
]);

// VRAIE horloge KDE Plasma 6 en format 24h français + Calendrier interactif au clic
var clock = panel.addWidget("org.kde.plasma.digitalclock");
clock.currentConfigGroup = ["Appearance"];
clock.writeConfig("use24hFormat", 2);
clock.writeConfig("showDate", true);
clock.writeConfig("dateFormat", "custom");
clock.writeConfig("customDateFormat", "dd/MM/yyyy");

// VRAI bouton Afficher le bureau
panel.addWidget("org.kde.plasma.showdesktop");
