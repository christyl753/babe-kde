import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.taskmanager as TaskManager

PlasmoidItem {
    id: headerRoot

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    Layout.minimumWidth: 520
    Layout.minimumHeight: 110
    Layout.preferredWidth: 1340
    Layout.preferredHeight: 185

    TaskManager.VirtualDesktopInfo {
        id: virtualDesktopInfo
    }

    readonly property bool onPrimarySpace: !Plasmoid.configuration.onlyOnFirstDesktop
        || !virtualDesktopInfo.desktopIds
        || virtualDesktopInfo.desktopIds.length <= 1
        || virtualDesktopInfo.currentDesktop === virtualDesktopInfo.desktopIds[0]

    readonly property real uiScale: Math.max(0.62, Math.min(1.22, Math.min(width / 1320.0, height / 172.0)))
    readonly property string serifFont: Qt.fontFamilies().indexOf("Playfair Display") !== -1
        ? "Playfair Display"
        : (Qt.fontFamilies().indexOf("C059") !== -1 ? "C059" : "Noto Serif")

    property string currentTimeText: "21:08"
    property string currentDateText: "Vendredi 27 novembre"
    property string timeOfDayNote: "Une soirée dans notre petit univers."
    property string activeWallpaperMode: Plasmoid.configuration.wallpaperMode || "illustration"
    property string activeOwnerFilter: "all" // "all" | "p1" (Moi / J1) | "p2" (Elle / J2)
    property string pendingAddOwner: "p2"
    property var selectedWallpaperPhotos: [] // [{path, owner}]
    property int p1Count: 0
    property int p2Count: 0
    property string decorHint: "Duo place Moi à gauche et Elle à droite ; clique sur le badge d'une photo pour changer."

    // Palette dynamique mise à jour instantanément (0ms) depuis wallpaper_modes.py
    property color palCardBg: "#2A2031"
    property color palCardBorder: "#7A5B6E"
    property color palPillBg: "#453244"
    property color palPillHover: "#5B4156"
    property color palAccent: "#EAB5CA"
    property color palAccentHover: "#F5C6D8"
    property color palAccentText: "#3F2937"

    function filteredWallpaperPhotos() {
        if (activeOwnerFilter === "all") return selectedWallpaperPhotos;
        var out = [];
        for (var i = 0; i < selectedWallpaperPhotos.length; i++) {
            if (selectedWallpaperPhotos[i].owner === activeOwnerFilter) {
                out.push(selectedWallpaperPhotos[i]);
            }
        }
        return out;
    }

    FileDialog {
        id: wallpaperPhotoPicker
        title: headerRoot.pendingAddOwner === "p1"
            ? "Choisir mes photos (Joueur 1 · Moi)"
            : "Choisir ses photos (Joueur 2 · Elle)"
        fileMode: FileDialog.OpenFiles
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp)"]
        onAccepted: {
            var scriptPath = Qt.resolvedUrl("../scripts/wallpaper_modes.py").toString().replace("file://", "");
            var args = [];
            for (var i = 0; i < selectedFiles.length; i++) {
                args.push("'" + selectedFiles[i].toString().replace(/'/g, "'\\''") + "'");
            }
            if (args.length > 0) {
                wpRunner.exec("python3 \"" + scriptPath + "\" add " + headerRoot.pendingAddOwner + " " + args.join(" "));
            }
        }
    }

    P5Support.DataSource {
        id: wpRunner
        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) {
            var out = (data["stdout"] || "").trim();
            if (out.length > 0) {
                try {
                    var parsed = JSON.parse(out);
                    if (parsed.mode) {
                        headerRoot.activeWallpaperMode = parsed.mode;
                        Plasmoid.configuration.wallpaperMode = parsed.mode;
                    }
                    if (parsed.photos) {
                        headerRoot.selectedWallpaperPhotos = parsed.photos;
                    }
                    headerRoot.p1Count = parsed.p1 ? parsed.p1.length : 0;
                    headerRoot.p2Count = parsed.p2 ? parsed.p2.length : 0;
                    if (parsed.palette) {
                        if (parsed.palette.cardBg) headerRoot.palCardBg = parsed.palette.cardBg;
                        if (parsed.palette.cardBorder) headerRoot.palCardBorder = parsed.palette.cardBorder;
                        if (parsed.palette.pillBg) headerRoot.palPillBg = parsed.palette.pillBg;
                        if (parsed.palette.pillHover) headerRoot.palPillHover = parsed.palette.pillHover;
                        if (parsed.palette.accent) headerRoot.palAccent = parsed.palette.accent;
                        if (parsed.palette.accentHover) headerRoot.palAccentHover = parsed.palette.accentHover;
                        if (parsed.palette.accentText) headerRoot.palAccentText = parsed.palette.accentText;
                    }
                    if (parsed.status === "no_photos") {
                        headerRoot.decorHint = "Ajoute des photos pour Moi (J1) et/ou Elle (J2) ci-dessous.";
                    } else {
                        headerRoot.decorHint = "Duo place Moi à gauche et Elle à droite ; clique sur le badge d'une photo pour basculer.";
                    }
                } catch (e) {}
            }
            disconnectSource(source);
        }
        function exec(cmd) {
            connectSource(cmd);
        }
    }

    function refreshWallpaperSelection() {
        var scriptPath = Qt.resolvedUrl("../scripts/wallpaper_modes.py").toString().replace("file://", "");
        wpRunner.exec("python3 \"" + scriptPath + "\" list");
    }

    function applyDecorMode(mode) {
        var scriptPath = Qt.resolvedUrl("../scripts/wallpaper_modes.py").toString().replace("file://", "");
        wpRunner.exec("python3 \"" + scriptPath + "\" " + mode);
    }

    function pickPhotosForOwner(owner) {
        var scriptPath = Qt.resolvedUrl("../scripts/wallpaper_modes.py").toString().replace("file://", "");
        wpRunner.exec("python3 \"" + scriptPath + "\" pick " + owner);
    }

    function promotePhoto(path) {
        var scriptPath = Qt.resolvedUrl("../scripts/wallpaper_modes.py").toString().replace("file://", "");
        var esc = path.replace(/'/g, "'\\''");
        wpRunner.exec("python3 \"" + scriptPath + "\" promote '" + esc + "'");
    }

    function togglePhotoOwner(path) {
        var scriptPath = Qt.resolvedUrl("../scripts/wallpaper_modes.py").toString().replace("file://", "");
        var esc = path.replace(/'/g, "'\\''");
        wpRunner.exec("python3 \"" + scriptPath + "\" toggle '" + esc + "'");
    }

    function removeSelectedPhoto(path) {
        var scriptPath = Qt.resolvedUrl("../scripts/wallpaper_modes.py").toString().replace("file://", "");
        var esc = path.replace(/'/g, "'\\''");
        wpRunner.exec("python3 \"" + scriptPath + "\" remove '" + esc + "'");
    }

    function updateClock() {
        var now = new Date();
        var hh = String(now.getHours()).padStart(2, "0");
        var mm = String(now.getMinutes()).padStart(2, "0");
        headerRoot.currentTimeText = hh + ":" + mm;

        var days = ["Dimanche", "Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi"];
        var months = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"];
        headerRoot.currentDateText = days[now.getDay()] + " " + now.getDate() + " " + months[now.getMonth()];

        var h = now.getHours();
        if (h >= 5 && h < 12) {
            headerRoot.timeOfDayNote = "Un doux réveil dans notre petit univers.";
        } else if (h >= 12 && h < 18) {
            headerRoot.timeOfDayNote = "Une belle journée dans notre petit univers.";
        } else {
            headerRoot.timeOfDayNote = "Une soirée dans notre petit univers.";
        }
    }

    Component.onCompleted: {
        refreshWallpaperSelection();
    }

    Timer {
        interval: 10000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: headerRoot.updateClock()
    }

    // =========================================================================
    // TIROIR "VOTRE DÉCOR" DÉPLIABLE DEPUIS LE PETIT CŒUR EN HAUT (MOI J1 / ELLE J2)
    // =========================================================================
    QQC2.Popup {
        id: decorDrawer
        modal: false
        focus: true
        width: 590
        height: 470
        x: Math.round((headerRoot.width - width) / 2)
        y: 36
        padding: 0
        closePolicy: QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnPressOutside

        onOpened: headerRoot.refreshWallpaperSelection()

        background: Rectangle {
            radius: 20
            color: Qt.rgba(headerRoot.palCardBg.r, headerRoot.palCardBg.g, headerRoot.palCardBg.b, 0.96)
            border.color: headerRoot.palCardBorder
            border.width: 1

            Behavior on color { ColorAnimation { duration: 300 } }
            Behavior on border.color { ColorAnimation { duration: 300 } }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                ColumnLayout {
                    spacing: 2
                    Text {
                        text: "VOTRE DÉCOR, À CHACUN SA FAÇON"
                        font.family: "Inter"
                        font.pixelSize: 10
                        font.letterSpacing: 1.4
                        font.weight: Font.DemiBold
                        color: "#DDB6C8"
                    }
                    Text {
                        text: "Un fond qui parle de vous."
                        font.family: headerRoot.serifFont
                        font.pixelSize: 24
                        color: "#FFF0F5"
                    }
                }
                Item { Layout.fillWidth: true }
                Rectangle {
                    width: 30; height: 30; radius: 9
                    color: closeDrawerArea.containsMouse ? "#4D374B" : "#372838"
                    Text { anchors.centerIn: parent; text: "×"; font.pixelSize: 16; color: "#FAF5F7" }
                    MouseArea {
                        id: closeDrawerArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: decorDrawer.close()
                    }
                }
            }

            // Boutons des 3 modes (Illustration / Duo Moi+Elle / Mosaïque)
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Repeater {
                    model: [
                        { key: "illustration", label: "Illustration" },
                        { key: "duo", label: "Duo (Moi + Elle)" },
                        { key: "mosaic", label: "Mosaïque" }
                    ]

                    Rectangle {
                        readonly property bool selected: headerRoot.activeWallpaperMode === modelData.key
                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        radius: 10
                        color: selected ? headerRoot.palAccent : (mHover.containsMouse ? headerRoot.palPillHover : headerRoot.palPillBg)

                        Behavior on color { ColorAnimation { duration: 220 } }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.label
                            font.family: "Inter"
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: parent.selected ? headerRoot.palAccentText : "#F9E4EE"
                        }

                        MouseArea {
                            id: mHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: headerRoot.applyDecorMode(modelData.key)
                        }
                    }
                }
            }

            // Filtre & Ajout Joueur 1 (Moi) / Joueur 2 (Elle)
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: [
                        { key: "all", label: "Tous (" + (headerRoot.p1Count + headerRoot.p2Count) + ")", accent: "#EAB5CA" },
                        { key: "p1", label: "J1 · Moi (" + headerRoot.p1Count + ")", accent: "#C5B4E3" },
                        { key: "p2", label: "J2 · Elle (" + headerRoot.p2Count + ")", accent: "#EAB5CA" }
                    ]

                    Rectangle {
                        readonly property bool isSel: headerRoot.activeOwnerFilter === modelData.key
                        height: 28
                        width: fLbl.implicitWidth + 18
                        radius: 8
                        color: isSel ? modelData.accent : "#322536"
                        border.color: isSel ? modelData.accent : "#4D3952"
                        border.width: 1

                        Text {
                            id: fLbl
                            anchors.centerIn: parent
                            text: modelData.label
                            font.family: "Inter"
                            font.pixelSize: 11
                            font.weight: isSel ? Font.DemiBold : Font.Normal
                            color: isSel ? "#241928" : "#DFCED8"
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: headerRoot.activeOwnerFilter = modelData.key
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // + Photo J1 (Moi)
                Rectangle {
                    height: 28
                    width: addP1Lbl.implicitWidth + 16
                    radius: 8
                    color: addP1Hover.containsMouse ? "#D7C9F0" : "#C5B4E3"
                    Text {
                        id: addP1Lbl
                        anchors.centerIn: parent
                        text: "+ Moi"
                        font.family: "Inter"
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: "#241928"
                    }
                    MouseArea {
                        id: addP1Hover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: headerRoot.pickPhotosForOwner("p1")
                    }
                }

                // + Photo J2 (Elle)
                Rectangle {
                    height: 28
                    width: addP2Lbl.implicitWidth + 16
                    radius: 8
                    color: addP2Hover.containsMouse ? "#F5C6D8" : "#EAB5CA"
                    Text {
                        id: addP2Lbl
                        anchors.centerIn: parent
                        text: "+ Elle"
                        font.family: "Inter"
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: "#3F2937"
                    }
                    MouseArea {
                        id: addP2Hover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: headerRoot.pickPhotosForOwner("p2")
                    }
                }
            }

            // Grille des photos sélectionnées avec badge J1 (Moi) / J2 (Elle) cliquable
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 14
                color: "#211927"
                border.color: "#3F3044"
                border.width: 1
                clip: true

                Text {
                    anchors.centerIn: parent
                    visible: headerRoot.filteredWallpaperPhotos().length === 0
                    text: "Aucune photo dans cette catégorie — utilise « + Moi » ou « + Elle »."
                    font.family: "Inter"
                    font.pixelSize: 12
                    color: "#A896A2"
                }

                GridView {
                    id: photosGrid
                    anchors.fill: parent
                    anchors.margins: 10
                    visible: headerRoot.filteredWallpaperPhotos().length > 0
                    cellWidth: Math.floor(width / 4)
                    cellHeight: 88
                    clip: true
                    model: headerRoot.filteredWallpaperPhotos()

                    delegate: Item {
                        width: photosGrid.cellWidth
                        height: photosGrid.cellHeight

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 4
                            radius: 10
                            color: "#342638"
                            border.color: modelData.owner === "p1" ? "#C5B4E3" : "#EAB5CA"
                            border.width: 1.2
                            clip: true

                            HoverHandler { id: thumbHover }

                            Image {
                                anchors.fill: parent
                                source: "file://" + modelData.path
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }

                            // Clic sur la miniature = définir comme photo principale (★) pour le mode Duo
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: headerRoot.promotePhoto(modelData.path)
                            }

                            // Étoile ★ si c'est la photo active choisie pour Moi ou Elle
                            Rectangle {
                                visible: Boolean(modelData.isPrimary)
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.margins: 4
                                width: 18
                                height: 18
                                radius: 9
                                color: "#D9231926"
                                Text {
                                    anchors.centerIn: parent
                                    text: "★"
                                    font.pixelSize: 10
                                    color: "#F2B8CC"
                                }
                            }

                            // Badge J1 Moi / J2 Elle cliquable pour basculer entre Moi et Elle
                            Rectangle {
                                anchors.left: parent.left
                                anchors.bottom: parent.bottom
                                anchors.margins: 4
                                height: 18
                                width: ownerTag.implicitWidth + 10
                                radius: 6
                                color: modelData.owner === "p1" ? "#E6C5B4E3" : "#E6EAB5CA"

                                Text {
                                    id: ownerTag
                                    anchors.centerIn: parent
                                    text: modelData.owner === "p1" ? "J1 · Moi" : "J2 · Elle"
                                    font.family: "Inter"
                                    font.pixelSize: 9
                                    font.weight: Font.DemiBold
                                    color: "#241928"
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: headerRoot.togglePhotoOwner(modelData.path)
                                }
                            }

                            // Bouton × pour retirer cette photo
                            Rectangle {
                                visible: thumbHover.hovered
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: 4
                                width: 18
                                height: 18
                                radius: 9
                                color: "#D9231926"
                                Text {
                                    anchors.centerIn: parent
                                    text: "×"
                                    font.pixelSize: 12
                                    color: "#F2B8CC"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: headerRoot.removeSelectedPhoto(modelData.path)
                                }
                            }
                        }
                    }
                }
            }

            Text {
                text: headerRoot.decorHint
                font.family: "Inter"
                font.pixelSize: 11
                color: "#CBB6C3"
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }
    }

    fullRepresentation: Item {
        anchors.fill: parent
        visible: headerRoot.onPrimarySpace
        opacity: headerRoot.onPrimarySpace ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation { duration: 180 }
        }

        // LANGUETTE CŒUR RÉTRACTÉE DANS LA BORDURE HAUTE
        Rectangle {
            id: heartTab
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            height: 28
            width: heartTabRow.implicitWidth + 20
            radius: 14
            color: decorDrawer.opened || heartTabArea.containsMouse
                ? Qt.rgba(headerRoot.palPillBg.r, headerRoot.palPillBg.g, headerRoot.palPillBg.b, 0.92)
                : Qt.rgba(headerRoot.palCardBg.r, headerRoot.palCardBg.g, headerRoot.palCardBg.b, 0.84)
            border.color: decorDrawer.opened || heartTabArea.containsMouse ? headerRoot.palAccent : headerRoot.palCardBorder
            border.width: 1
            z: 5

            Behavior on color { ColorAnimation { duration: 250 } }
            Behavior on border.color { ColorAnimation { duration: 250 } }

            Row {
                id: heartTabRow
                anchors.centerIn: parent
                spacing: 6

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "♡"
                    font.pixelSize: 14
                    font.bold: true
                    color: headerRoot.palAccent
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: heartTabArea.containsMouse || decorDrawer.opened
                    text: "Votre décor"
                    font.family: "Inter"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: "#F9E4EE"
                }
            }

            MouseArea {
                id: heartTabArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (decorDrawer.opened) {
                        decorDrawer.close();
                    } else {
                        decorDrawer.open();
                    }
                }
            }
        }

        RowLayout {
            anchors.fill: parent
            spacing: Math.round(24 * headerRoot.uiScale)

            // 1. COLONNE GAUCHE : "TOI & MOI / NOTRE ESPACE" + "Un peu de nous, partout."
            ColumnLayout {
                Layout.alignment: Qt.AlignTop
                spacing: Math.round(10 * headerRoot.uiScale)

                Text {
                    text: Plasmoid.configuration.leftKicker || "TOI & MOI  /  NOTRE ESPACE"
                    font.family: "Inter"
                    font.pixelSize: Math.max(9, Math.round(11 * headerRoot.uiScale))
                    font.letterSpacing: 2.1
                    font.weight: Font.Medium
                    color: "#D9C8D1"
                }

                Text {
                    text: Plasmoid.configuration.leftTitle || "Un peu de nous,\npartout."
                    font.family: headerRoot.serifFont
                    font.pixelSize: Math.max(24, Math.round(46 * headerRoot.uiScale))
                    lineHeight: 1.10
                    color: "#FAF5F7"
                }
            }

            Item { Layout.fillWidth: true }

            // 2. COLONNE DROITE : Horloge alignée sur le bord gauche de la carte photo
            ColumnLayout {
                Layout.alignment: Qt.AlignTop
                Layout.preferredWidth: Math.round(headerRoot.width * 0.278)
                spacing: Math.round(4 * headerRoot.uiScale)

                Text {
                    text: headerRoot.currentTimeText
                    font.family: "Inter"
                    font.pixelSize: Math.max(40, Math.round(80 * headerRoot.uiScale))
                    font.weight: Font.Light
                    color: "#FAF5F7"
                }

                Text {
                    text: headerRoot.currentDateText
                    font.family: "Inter"
                    font.pixelSize: Math.max(12, Math.round(16 * headerRoot.uiScale))
                    font.weight: Font.Medium
                    color: "#EFE5EA"
                }

                Text {
                    text: headerRoot.timeOfDayNote
                    font.family: "Inter"
                    font.pixelSize: Math.max(10, Math.round(13 * headerRoot.uiScale))
                    color: "#B4A2AC"
                }
            }
        }
    }
}
