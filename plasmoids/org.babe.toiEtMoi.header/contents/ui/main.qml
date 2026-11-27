import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: headerRoot

    Plasmoid.backgroundHints: "NoBackground"
    preferredRepresentation: fullRepresentation

    Layout.minimumWidth: 850
    Layout.minimumHeight: 165
    Layout.preferredWidth: 1280
    Layout.preferredHeight: 185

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
        interval: 15000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: headerRoot.updateClock()
    }

    fullRepresentation: Item {
        anchors.fill: parent

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 40

            // Colonne Gauche : "TOI & MOI / NOTRE ESPACE" + "Un peu de nous, partout."
            ColumnLayout {
                Layout.alignment: Qt.AlignTop
                spacing: 12

                Text {
                    text: Plasmoid.configuration.leftKicker || "TOI & MOI  /  NOTRE ESPACE"
                    font.family: "Inter"
                    font.pixelSize: 11
                    font.letterSpacing: 2.2
                    font.weight: Font.Medium
                    color: "#D9C8D1"
                }

                Text {
                    text: Plasmoid.configuration.leftTitle || "Un peu de nous,\npartout."
                    font.family: "Playfair Display"
                    font.pixelSize: 44
                    lineHeight: 1.12
                    color: "#FAF5F7"
                }
            }

            Item { Layout.fillWidth: true }

            // Colonne Droite : Grande horloge "21:08" + Date + "Une soirée dans notre petit univers."
            ColumnLayout {
                Layout.alignment: Qt.AlignTop
                spacing: 4

                Text {
                    text: headerRoot.currentTimeText
                    font.family: "Inter"
                    font.pixelSize: 78
                    font.weight: Font.Light
                    color: "#FAF5F7"
                }

                Text {
                    text: headerRoot.currentDateText
                    font.family: "Inter"
                    font.pixelSize: 16
                    font.weight: Font.Medium
                    color: "#EFE5EA"
                }

                Text {
                    text: headerRoot.timeOfDayNote
                    font.family: "Inter"
                    font.pixelSize: 13
                    color: "#B4A2AC"
                }
            }
        }
    }
}
