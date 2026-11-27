import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.taskmanager as TaskManager

PlasmoidItem {
    id: headerRoot

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    Layout.minimumWidth: 420
    Layout.minimumHeight: 90
    Layout.preferredWidth: 1280
    Layout.preferredHeight: 175

    TaskManager.VirtualDesktopInfo {
        id: virtualDesktopInfo
    }

    readonly property bool onPrimarySpace: !Plasmoid.configuration.onlyOnFirstDesktop
        || !virtualDesktopInfo.desktopIds
        || virtualDesktopInfo.desktopIds.length <= 1
        || virtualDesktopInfo.currentDesktop === virtualDesktopInfo.desktopIds[0]

    readonly property real uiScale: Math.max(0.62, Math.min(1.25, Math.min(width / 1200.0, height / 165.0)))
    readonly property string serifFont: Qt.fontFamilies().indexOf("Playfair Display") !== -1
        ? "Playfair Display"
        : (Qt.fontFamilies().indexOf("C059") !== -1 ? "C059" : "Noto Serif")

    property string currentTimeText: "21:08"
    property string currentDateText: "Vendredi 27 novembre"
    property string timeOfDayNote: "Une soirée dans notre petit univers."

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

            // Colonne Gauche : "TOI & MOI / NOTRE ESPACE" + "Un peu de nous, partout."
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

            // Colonne Droite : Alignée exactement sur le bord gauche de la colonne droite (Cadre Photo)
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
