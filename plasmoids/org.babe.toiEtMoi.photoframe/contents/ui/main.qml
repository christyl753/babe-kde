import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs
import QtQuick.Effects
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.taskmanager as TaskManager

PlasmoidItem {
    id: photoRoot

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    Layout.minimumWidth: 240
    Layout.minimumHeight: 280
    Layout.preferredWidth: 368
    Layout.preferredHeight: 406

    TaskManager.VirtualDesktopInfo {
        id: virtualDesktopInfo
    }

    readonly property bool onPrimarySpace: !Plasmoid.configuration.onlyOnFirstDesktop
        || !virtualDesktopInfo.desktopIds
        || virtualDesktopInfo.desktopIds.length <= 1
        || virtualDesktopInfo.currentDesktop === virtualDesktopInfo.desktopIds[0]

    readonly property real uiScale: Math.max(0.58, Math.min(1.22, Math.min(width / 368.0, height / 406.0)))
    readonly property string serifFont: Qt.fontFamilies().indexOf("Playfair Display") !== -1
        ? "Playfair Display"
        : (Qt.fontFamilies().indexOf("C059") !== -1 ? "C059" : "Noto Serif")

    property var albumPhotos: []
    property string ownerFilter: "all" // "all" | "p1" (Moi) | "p2" (Elle)
    property int currentIndex: 0

    // Palette dynamique mise à jour en temps réel depuis les photos du fond d'écran
    property color palCardBg: "#2B2130"
    property color palCardBorder: "#59D9ACBF"
    property color palPillBg: "#3D2D42"
    property color palAccent: "#EAB5CA"
    property color palAccentHover: "#F4C5D8"
    property color palAccentText: "#241928"
    property color palTextSecondary: "#D7BECB"

    function filteredPhotos() {
        if (ownerFilter === "all") return albumPhotos;
        var res = [];
        for (var i = 0; i < albumPhotos.length; i++) {
            var o = albumPhotos[i].owner || "p2";
            if (o === ownerFilter) res.push(albumPhotos[i]);
        }
        return res;
    }

    P5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) {
            if (source.indexOf("BABE_PALETTE") !== -1) {
                var rawP = (data["stdout"] || "").trim();
                if (rawP.length > 0) {
                    try {
                        var pal = JSON.parse(rawP);
                        if (pal.cardBgAlt) photoRoot.palCardBg = pal.cardBgAlt;
                        if (pal.cardBorder) photoRoot.palCardBorder = pal.cardBorder;
                        if (pal.pillBg) photoRoot.palPillBg = pal.pillBg;
                        if (pal.accent) photoRoot.palAccent = pal.accent;
                        if (pal.accentHover) photoRoot.palAccentHover = pal.accentHover;
                        if (pal.accentText) photoRoot.palAccentText = pal.accentText;
                        if (pal.textSecondary) photoRoot.palTextSecondary = pal.textSecondary;
                    } catch (e) {}
                }
                disconnectSource(source);
            } else if (source.indexOf("BABE_READ_PHOTOS") !== -1) {
                var raw = (data["stdout"] || "").trim();
                if (raw.length > 0) {
                    try {
                        var parsed = JSON.parse(raw);
                        photoRoot.albumPhotos = parsed.photos || [];
                        if (photoRoot.currentIndex >= photoRoot.albumPhotos.length) {
                            photoRoot.currentIndex = 0;
                        }
                    } catch (e) {}
                }
                disconnectSource(source);
            } else {
                disconnectSource(source);
                photoRoot.loadAlbumState();
            }
        }
        function exec(cmd) {
            connectSource(cmd);
        }
    }

    function currentPhoto() {
        var list = filteredPhotos();
        if (list && list.length > 0 && currentIndex >= 0 && currentIndex < list.length) {
            return list[currentIndex];
        }
        if (list && list.length > 0) {
            return list[0];
        }
        return null;
    }

    function nextPhoto() {
        var list = filteredPhotos();
        if (list.length > 1) {
            currentIndex = (currentIndex + 1) % list.length;
        }
    }

    function prevPhoto() {
        var list = filteredPhotos();
        if (list.length > 1) {
            currentIndex = (currentIndex - 1 + list.length) % list.length;
        }
    }

    function loadAlbumState() {
        executable.exec("cat \"${XDG_DATA_HOME:-$HOME/.local/share}/babe-kde/state.json\" 2>/dev/null # BABE_READ_PHOTOS");
        executable.exec("cat \"${XDG_DATA_HOME:-$HOME/.local/share}/babe-kde/theme-palette.json\" 2>/dev/null # BABE_PALETTE");
    }

    Timer {
        interval: 4500
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: photoRoot.loadAlbumState()
    }

    Timer {
        interval: Math.max(6, Plasmoid.configuration.slideshowIntervalSec || 20) * 1000
        running: photoRoot.albumPhotos.length > 1
        repeat: true
        onTriggered: photoRoot.nextPhoto()
    }

    // Sélection d'une ou plusieurs photos souvenirs sur cet appareil
    FileDialog {
        id: addPhotoDialog
        title: "Choisir les photos affichées"
        fileMode: FileDialog.OpenFiles
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp)"]
        onAccepted: {
            var scriptPath = Qt.resolvedUrl("../scripts/save_photo.py").toString().replace("file://", "");
            var args = [];
            for (var i = 0; i < selectedFiles.length; i++) {
                args.push("'" + selectedFiles[i].toString().replace(/'/g, "'\\''") + "'");
            }
            if (args.length > 0) {
                var targetOwner = photoRoot.ownerFilter === "p1" ? "p1" : "p2";
                executable.exec("python3 \"" + scriptPath + "\" " + targetOwner + " " + args.join(" "));
                photoRoot.currentIndex = 0;
            }
        }
    }

    fullRepresentation: Item {
        anchors.fill: parent
        visible: photoRoot.onPrimarySpace
        opacity: photoRoot.onPrimarySpace ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation { duration: 180 }
        }

        // Carte Figma 14:4431 ("LES PHOTOS QUI COMPTENT — Toi, tout simplement.")
        Rectangle {
            anchors.fill: parent
            radius: Math.round(24 * photoRoot.uiScale)
            color: photoRoot.palCardBg
            border.color: photoRoot.palCardBorder
            border.width: 1
            clip: true

            Behavior on color { ColorAnimation { duration: 350 } }
            Behavior on border.color { ColorAnimation { duration: 350 } }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: Math.round(18 * photoRoot.uiScale)
                anchors.rightMargin: Math.round(18 * photoRoot.uiScale)
                anchors.topMargin: Math.round(17 * photoRoot.uiScale)
                anchors.bottomMargin: Math.round(16 * photoRoot.uiScale)
                spacing: Math.round(12 * photoRoot.uiScale)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: "LES PHOTOS QUI COMPTENT"
                        font.family: "Inter"
                        font.pixelSize: Math.max(9, Math.round(10 * photoRoot.uiScale))
                        font.letterSpacing: 1.4
                        font.weight: Font.DemiBold
                        color: photoRoot.palAccent
                    }

                    Item { Layout.fillWidth: true }

                    // Sélecteur discret Tous / Moi (J1) / Elle (J2)
                    Repeater {
                        model: [
                            { key: "all", label: "Tous", isP1: false },
                            { key: "p1", label: "Moi", isP1: true },
                            { key: "p2", label: "Elle", isP1: false }
                        ]

                        Rectangle {
                            readonly property bool active: photoRoot.ownerFilter === modelData.key
                            height: Math.max(18, Math.round(20 * photoRoot.uiScale))
                            width: pfLbl.implicitWidth + 12
                            radius: 6
                            color: active ? (modelData.isP1 ? "#C5B4E3" : photoRoot.palAccent) : photoRoot.palPillBg

                            Behavior on color { ColorAnimation { duration: 250 } }

                            Text {
                                id: pfLbl
                                anchors.centerIn: parent
                                text: modelData.label
                                font.family: "Inter"
                                font.pixelSize: Math.max(8, Math.round(9 * photoRoot.uiScale))
                                font.weight: active ? Font.DemiBold : Font.Normal
                                color: active ? photoRoot.palAccentText : "#D6C4CE"
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    photoRoot.ownerFilter = modelData.key;
                                    photoRoot.currentIndex = 0;
                                }
                            }
                        }
                    }
                }

                // Aperçu rectangulaire arrondi 16px (Illustration officielle Figma OU vos photos)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: Math.round(16 * photoRoot.uiScale)
                    color: "#593B4C"
                    clip: true

                    // Illustration officielle couple dans un cœur en attendant vos photos
                    Image {
                        anchors.fill: parent
                        anchors.margins: Math.round(6 * photoRoot.uiScale)
                        source: Qt.resolvedUrl("../assets/couple-heart-illustration.svg")
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        visible: slideImage.status !== Image.Ready
                    }

                    // Photo réelle découpée proprement aux coins arrondis 16px via MultiEffect
                    Image {
                        id: slideImage
                        anchors.fill: parent
                        source: photoRoot.currentPhoto() ? ("file://" + photoRoot.currentPhoto().localPath) : ""
                        fillMode: Image.PreserveAspectCrop
                        visible: false
                        asynchronous: true
                        layer.enabled: true
                    }

                    Rectangle {
                        id: photoRectMask
                        anchors.fill: parent
                        radius: Math.round(16 * photoRoot.uiScale)
                        color: "#FFFFFF"
                        visible: false
                        layer.enabled: true
                    }

                    MultiEffect {
                        anchors.fill: parent
                        source: slideImage
                        maskEnabled: true
                        maskSource: photoRectMask
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1.0
                        visible: slideImage.status === Image.Ready
                    }

                    // Badge discret en bas à gauche ("Fond illustré" ou "1 / N")
                    Rectangle {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.margins: Math.round(10 * photoRoot.uiScale)
                        height: Math.max(20, Math.round(22 * photoRoot.uiScale))
                        width: badgeLbl.implicitWidth + Math.round(20 * photoRoot.uiScale)
                        radius: Math.round(8 * photoRoot.uiScale)
                        color: "#D9342735"

                        Text {
                            id: badgeLbl
                            anchors.centerIn: parent
                            text: {
                                if (slideImage.status !== Image.Ready) return "Fond illustré";
                                var cp = photoRoot.currentPhoto();
                                var who = (cp && cp.owner === "p1") ? "J1 · Moi" : "J2 · Elle";
                                var total = photoRoot.filteredPhotos().length;
                                return who + " · " + (photoRoot.currentIndex + 1) + "/" + total;
                            }
                            font.family: "Inter"
                            font.pixelSize: Math.max(9, Math.round(10 * photoRoot.uiScale))
                            font.weight: Font.Medium
                            color: "#F7DBE7"
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (photoRoot.albumPhotos.length > 1) {
                                photoRoot.nextPhoto();
                            } else {
                                addPhotoDialog.open();
                            }
                        }
                        onWheel: function(wheel) {
                            if (wheel.angleDelta.y > 0) {
                                photoRoot.prevPhoto();
                            } else if (wheel.angleDelta.y < 0) {
                                photoRoot.nextPhoto();
                            }
                        }
                    }
                }

                // Titre Serif éditorial : "Toi, tout simplement."
                Text {
                    text: "Toi, tout simplement."
                    font.family: photoRoot.serifFont
                    font.pixelSize: Math.max(18, Math.round(25 * photoRoot.uiScale))
                    color: "#FFF1F6"
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                // Bouton accentué pleine largeur : "Choisir les photos affichées"
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(32, Math.round(38 * photoRoot.uiScale))
                    radius: Math.round(10 * photoRoot.uiScale)
                    color: chooseBtnArea.containsMouse ? photoRoot.palAccentHover : photoRoot.palAccent

                    Behavior on color { ColorAnimation { duration: 250 } }

                    Text {
                        anchors.centerIn: parent
                        text: "Choisir les photos affichées"
                        font.family: "Inter"
                        font.pixelSize: Math.max(10, Math.round(12 * photoRoot.uiScale))
                        font.weight: Font.Medium
                        color: photoRoot.palAccentText
                    }

                    MouseArea {
                        id: chooseBtnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            var scriptPath = Qt.resolvedUrl("../scripts/save_photo.py").toString().replace("file://", "");
                            var targetOwner = photoRoot.ownerFilter === "p1" ? "p1" : "p2";
                            executable.exec("python3 \"" + scriptPath + "\" pick " + targetOwner);
                        }
                    }
                }

                // Pied de carte Figma
                Text {
                    text: "Chaque appareil garde ses propres photos."
                    font.family: "Inter"
                    font.pixelSize: Math.max(9, Math.round(11 * photoRoot.uiScale))
                    color: "#D7BECB"
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }
        }
    }
}
