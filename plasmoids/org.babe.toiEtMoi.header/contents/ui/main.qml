import QtQuick
import QtQuick.Layouts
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
    property string pendingWallpaperMode: "duo"
    property string decorHint: "Vos deux photos en fondu, ou plusieurs souvenirs réunis."

    FileDialog {
        id: wallpaperPhotoPicker
        title: headerRoot.pendingWallpaperMode === "duo"
            ? "Choisis 2 photos pour ton fond Duo"
            : "Choisis les photos pour ton fond Mosaïque"
        fileMode: FileDialog.OpenFiles
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp)"]
        onAccepted: {
            var scriptPath = Qt.resolvedUrl("../scripts/wallpaper_modes.py").toString().replace("file://", "");
            var args = [];
            for (var i = 0; i < selectedFiles.length; i++) {
                args.push("'" + selectedFiles[i].toString().replace(/'/g, "'\\''") + "'");
            }
            if (args.length > 0) {
                headerRoot.activeWallpaperMode = headerRoot.pendingWallpaperMode;
                Plasmoid.configuration.wallpaperMode = headerRoot.pendingWallpaperMode;
                wpRunner.exec("python3 \"" + scriptPath + "\" " + headerRoot.pendingWallpaperMode + " " + args.join(" "));
            }
        }
    }

    P5Support.DataSource {
        id: wpRunner
        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) {
            var res = (data["stdout"] || "").trim();
            if (res === "no_photos") {
                headerRoot.activeWallpaperMode = "illustration";
                Plasmoid.configuration.wallpaperMode = "illustration";
                headerRoot.decorHint = "Choisis des photos pour générer ce fond d'écran.";
            } else if (res === "duo" || res === "mosaic" || res === "illustration") {
                headerRoot.decorHint = "Vos deux photos en fondu, ou plusieurs souvenirs réunis.";
            }
            disconnectSource(source);
        }
        function exec(cmd) {
            connectSource(cmd);
        }
    }

    function applyDecorMode(mode) {
        if (mode === "duo" || mode === "mosaic") {
            headerRoot.pendingWallpaperMode = mode;
            wallpaperPhotoPicker.open();
            return;
        }
        headerRoot.activeWallpaperMode = mode;
        Plasmoid.configuration.wallpaperMode = mode;
        var scriptPath = Qt.resolvedUrl("../scripts/wallpaper_modes.py").toString().replace("file://", "");
        wpRunner.exec("python3 \"" + scriptPath + "\" " + mode);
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

    Timer {
        interval: 10000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: headerRoot.updateClock()
    }

    fullRepresentation: Item {
        anchors.fill: parent
        visible: headerRoot.onPrimarySpace
        opacity: headerRoot.onPrimarySpace ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation { duration: 180 }
        }

        RowLayout {
            anchors.fill: parent
            spacing: Math.round(24 * headerRoot.uiScale)

            // 1. COLONNE GAUCHE : "TOI & MOI / NOTRE ESPACE" + "Un peu de nous, partout."
            ColumnLayout {
                Layout.alignment: Qt.AlignTop
                Layout.preferredWidth: Math.round(headerRoot.width * 0.25)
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
                    font.pixelSize: Math.max(24, Math.round(44 * headerRoot.uiScale))
                    lineHeight: 1.10
                    color: "#FAF5F7"
                }
            }

            Item { Layout.fillWidth: true }

            // 2. CARTE CENTRALE FIGMA : "VOTRE DÉCOR, À CHACUN SA FAÇON — Un fond qui parle de vous."
            Rectangle {
                Layout.alignment: Qt.AlignTop
                Layout.preferredWidth: Math.max(460, Math.round(headerRoot.width * 0.36))
                Layout.preferredHeight: Math.max(132, Math.round(154 * headerRoot.uiScale))
                radius: Math.round(18 * headerRoot.uiScale)
                color: "#E82D2333"
                border.color: "#99725366"
                border.width: 1
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(20 * headerRoot.uiScale)
                    anchors.rightMargin: Math.round(20 * headerRoot.uiScale)
                    anchors.topMargin: Math.round(14 * headerRoot.uiScale)
                    anchors.bottomMargin: Math.round(13 * headerRoot.uiScale)
                    spacing: Math.round(8 * headerRoot.uiScale)

                    Text {
                        text: "VOTRE DÉCOR, À CHACUN SA FAÇON"
                        font.family: "Inter"
                        font.pixelSize: Math.max(9, Math.round(10 * headerRoot.uiScale))
                        font.letterSpacing: 1.3
                        font.weight: Font.DemiBold
                        color: "#DDB6C8"
                    }

                    Text {
                        text: "Un fond qui parle de vous."
                        font.family: headerRoot.serifFont
                        font.pixelSize: Math.max(18, Math.round(24 * headerRoot.uiScale))
                        color: "#FFF0F5"
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(10 * headerRoot.uiScale)

                        Repeater {
                            model: [
                                { key: "illustration", label: "Illustration" },
                                { key: "duo", label: "Duo de photos" },
                                { key: "mosaic", label: "Mosaïque" }
                            ]

                            Rectangle {
                                readonly property bool selected: headerRoot.activeWallpaperMode === modelData.key
                                Layout.fillWidth: true
                                Layout.minimumWidth: modeLbl.implicitWidth + 22
                                Layout.preferredHeight: Math.max(28, Math.round(33 * headerRoot.uiScale))
                                radius: Math.round(10 * headerRoot.uiScale)
                                color: selected ? "#EAB5CA" : (modeArea.containsMouse ? "#5B4156" : "#493445")

                                Behavior on color { ColorAnimation { duration: 130 } }

                                Text {
                                    id: modeLbl
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    font.family: "Inter"
                                    font.pixelSize: Math.max(10, Math.round(12 * headerRoot.uiScale))
                                    font.weight: Font.Medium
                                    color: parent.selected ? "#3F2937" : "#F9E4EE"
                                }

                                MouseArea {
                                    id: modeArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: headerRoot.applyDecorMode(modelData.key)
                                }
                            }
                        }
                    }

                    Text {
                        text: headerRoot.decorHint
                        font.family: "Inter"
                        font.pixelSize: Math.max(10, Math.round(11 * headerRoot.uiScale))
                        color: "#D8C1CE"
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }
            }

            Item { Layout.fillWidth: true }

            // 3. COLONNE DROITE : Horloge alignée sur le bord gauche de la carte photo
            ColumnLayout {
                Layout.alignment: Qt.AlignTop
                Layout.preferredWidth: Math.round(headerRoot.width * 0.278)
                spacing: Math.round(4 * headerRoot.uiScale)

                Text {
                    text: headerRoot.currentTimeText
                    font.family: "Inter"
                    font.pixelSize: Math.max(40, Math.round(78 * headerRoot.uiScale))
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
