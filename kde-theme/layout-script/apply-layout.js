// Script KDE Plasma 6 (qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript)
// Configure le bureau "Toi & moi · Notre petit univers" exactement selon les maquettes 01, 02 et 03.

var allDesktops = desktops();
for (var i = 0; i < allDesktops.length; i++) {
    var d = allDesktops[i];
    d.wallpaperPlugin = "org.kde.image";
    d.currentConfigGroup = Array("Wallpaper", "org.kde.image", "General");
    d.writeConfig("Image", "file://" + userDataPath("data") + "/../wallpapers/NotrePetitUnivers/contents/images/3840x2160.svg");

    // 1. En-tête éditorial & Horloge ("Un peu de nous, partout." + 21:08)
    var headerWidget = d.addWidget("org.babe.toiEtMoi.header");
    headerWidget.currentConfigGroup = ["Configuration", "General"];
    headerWidget.writeConfig("leftTitle", "Un peu de nous,\npartout.");
    headerWidget.writeConfig("leftKicker", "TOI & MOI  /  NOTRE ESPACE");

    // 2. Widget Messages du Matin & Appairage ("Le mot de ce matin" + "Relier nos appareils")
    var morningWidget = d.addWidget("org.babe.toiEtMoi.morningmessage");
    morningWidget.currentConfigGroup = ["Configuration", "General"];
    morningWidget.writeConfig("partnerLabel", "Un message d'elle, rien que pour toi.");

    // 3. Widget Cadre Photo Diaporama & Album Perso ("LE PLUS BEAU DU DÉCOR — Nous, tout simplement.")
    var photoWidget = d.addWidget("org.babe.toiEtMoi.photoframe");
    photoWidget.currentConfigGroup = ["Configuration", "General"];
    photoWidget.writeConfig("slideshowIntervalSec", 20);
    photoWidget.writeConfig("cardTitle", "Nous, tout simplement.");
    photoWidget.writeConfig("cardSubtitle", "Notre petit coin à nous.");

    // 4. Widget Mini-Lecteur Musical ("Votre playlist à deux — Elisa")
    var musicWidget = d.addWidget("org.babe.toiEtMoi.music");
    musicWidget.currentConfigGroup = ["Configuration", "General"];
    musicWidget.writeConfig("playerTagline", "Une bande-son pour nous.");
}

// Configuration du panneau flottant inférieur (Maquettes 02 & 03)
var panel = new Panel();
panel.location = "bottom";
panel.height = 54;
panel.floating = true;
panel.alignment = "center";

// Bouton Menu KDE "Toi & moi" (icône cœur sur fond rose poudré)
var launcher = panel.addWidget("org.babe.toiEtMoi.launcher");

// Raccourcis d'applications épinglées (Firefox, Dolphin, Konsole, Elisa, System Settings)
var tasks = panel.addWidget("org.kde.plasma.icontasks");
tasks.currentConfigGroup = ["General"];
tasks.writeConfig("launchers", [
    "applications:firefox.desktop",
    "applications:org.kde.dolphin.desktop",
    "applications:org.kde.konsole.desktop",
    "applications:org.kde.elisa.desktop",
    "applications:systemsettings.desktop"
]);

panel.addWidget("org.kde.plasma.panelspacer");

// Sélecteur de bureaux ("01 Notre espace" | "02")
var pager = panel.addWidget("org.kde.plasma.pager");
pager.currentConfigGroup = ["General"];
pager.writeConfig("displayedText", "Name");
pager.writeConfig("showWindowIcons", false);

panel.addWidget("org.kde.plasma.panelspacer");

// Zone système & Horloge
panel.addWidget("org.kde.plasma.systemtray");
var clock = panel.addWidget("org.kde.plasma.digitalclock");
clock.currentConfigGroup = ["Appearance"];
clock.writeConfig("showDate", true);
clock.writeConfig("dateFormat", "shortDate");
panel.addWidget("org.kde.plasma.showdesktop");
