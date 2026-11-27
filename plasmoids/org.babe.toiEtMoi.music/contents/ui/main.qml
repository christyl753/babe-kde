import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: musicRoot

    Plasmoid.backgroundHints: "NoBackground"
    preferredRepresentation: fullRepresentation

    Layout.minimumWidth: 320
    Layout.minimumHeight: 118
    Layout.preferredWidth: 380
    Layout.preferredHeight: 132

    property string currentTrack: "Aucun titre en cours"
    property bool isPlaying: false

    P5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) {
            if (source.indexOf("playerctl metadata") !== -1) {
                var out = (data["stdout"] || "").trim();
                musicRoot.currentTrack = out.length > 0 ? out : "Aucun titre en cours";
            } else if (source.indexOf("playerctl status") !== -1) {
                var st = (data["stdout"] || "").trim();
                musicRoot.isPlaying = (st === "Playing");
            }
            disconnectSource(source);
        }
        function exec(cmd) {
            connectSource(cmd);
        }
    }

    Timer {
        interval: 3000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            executable.exec("playerctl metadata --format '{{ artist }} — {{ title }}' 2>/dev/null");
            executable.exec("playerctl status 2>/dev/null");
        }
    }

    fullRepresentation: Item {
        anchors.fill: parent

        Rectangle {
            anchors.fill: parent
            radius: 22
            color: "#221D26"
            border.color: "#433642"
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 20
                anchors.rightMargin: 20
                anchors.topMargin: 16
                anchors.bottomMargin: 14
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 14

                    // Icône note de musique dans carré prune
                    Rectangle {
                        width: 44
                        height: 44
                        radius: 12
                        color: "#3F313D"

                        Text {
                            anchors.centerIn: parent
                            text: "♫"
                            font.pixelSize: 18
                            color: "#F2B8CC"
                        }
                    }

                    // Titre "Votre playlist à deux" + piste en cours
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        Text {
                            text: Plasmoid.configuration.playlistTitle || "Votre playlist à deux"
                            font.family: "Inter"
                            font.pixelSize: 14
                            font.weight: Font.Medium
                            color: "#FAF5F7"
                        }

                        Text {
                            text: musicRoot.currentTrack
                            font.family: "Inter"
                            font.pixelSize: 12
                            color: "#9E8F98"
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    // Bouton Rond Rose Play/Pause
                    Rectangle {
                        width: 38
                        height: 38
                        radius: 19
                        color: playHover.containsMouse ? "#F8C8D9" : "#F2B8CC"

                        Text {
                            anchors.centerIn: parent
                            text: musicRoot.isPlaying ? "⏸" : "▷"
                            font.pixelSize: 15
                            font.bold: true
                            color: "#231A22"
                        }

                        MouseArea {
                            id: playHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                executable.exec("playerctl play-pause || elisa &");
                                musicRoot.isPlaying = !musicRoot.isPlaying;
                            }
                        }
                    }
                }

                // Ligne de séparation
                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: "#332B36"
                }

                // Pied de carte : "Elisa" --- "Une bande-son pour nous."
                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: Plasmoid.configuration.playerName || "Elisa"
                        font.family: "Inter"
                        font.pixelSize: 11
                        color: "#A898A1"
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: Plasmoid.configuration.playerTagline || "Une bande-son pour nous."
                        font.family: "Inter"
                        font.pixelSize: 11
                        color: "#A898A1"
                    }
                }
            }
        }
    }
}
