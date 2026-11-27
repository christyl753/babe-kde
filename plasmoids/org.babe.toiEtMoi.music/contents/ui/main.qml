import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.taskmanager as TaskManager

PlasmoidItem {
    id: musicRoot

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    Layout.minimumWidth: 220
    Layout.minimumHeight: 88
    Layout.preferredWidth: 370
    Layout.preferredHeight: 120

    TaskManager.VirtualDesktopInfo {
        id: virtualDesktopInfo
    }

    readonly property bool onPrimarySpace: !Plasmoid.configuration.onlyOnFirstDesktop
        || !virtualDesktopInfo.desktopIds
        || virtualDesktopInfo.desktopIds.length <= 1
        || virtualDesktopInfo.currentDesktop === virtualDesktopInfo.desktopIds[0]

    readonly property real uiScale: Math.max(0.62, Math.min(1.22, Math.min(width / 365.0, height / 118.0)))

    property string currentTrack: "Aucun titre en cours"
    property bool isPlaying: false
    property string detectedPlayerLabel: Plasmoid.configuration.playerName || "Elisa"
    property string detectedPlayerBin: "elisa"

    P5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) {
            if (source.indexOf("BABE_MPRIS_POLL") !== -1) {
                var lines = (data["stdout"] || "").trim().split("\n");
                var st = (lines[0] || "").trim();
                var track = (lines[1] || "").trim();
                musicRoot.isPlaying = (st === "Playing");
                musicRoot.currentTrack = (track.length > 0 && track !== "—") ? track : "Aucun titre en cours";
            } else if (source.indexOf("BABE_DETECT_PLAYER") !== -1) {
                var p = (data["stdout"] || "").trim();
                if (p === "vlc") {
                    musicRoot.detectedPlayerBin = "vlc";
                    musicRoot.detectedPlayerLabel = "VLC";
                } else if (p === "elisa") {
                    musicRoot.detectedPlayerBin = "elisa";
                    musicRoot.detectedPlayerLabel = "Elisa";
                }
            }
            disconnectSource(source);
        }
        function exec(cmd) {
            connectSource(cmd);
        }
    }

    Component.onCompleted: {
        executable.exec("if command -v elisa >/dev/null 2>&1; then echo elisa; elif command -v vlc >/dev/null 2>&1; then echo vlc; fi # BABE_DETECT_PLAYER");
    }

    Timer {
        interval: 2500
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            executable.exec("sh -c 'st=$(playerctl status 2>/dev/null || echo Stopped); tr=$(playerctl metadata --format \"{{ artist }} — {{ title }}\" 2>/dev/null || true); printf \"%s\\n%s\\n\" \"$st\" \"$tr\"' # BABE_MPRIS_POLL");
        }
    }

    fullRepresentation: Item {
        anchors.fill: parent
        visible: musicRoot.onPrimarySpace
        opacity: musicRoot.onPrimarySpace ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation { duration: 180 }
        }

        Rectangle {
            anchors.fill: parent
            radius: Math.round(22 * musicRoot.uiScale)
            color: "#221D26"
            border.color: "#433642"
            border.width: 1
            clip: true

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: Math.round(20 * musicRoot.uiScale)
                anchors.rightMargin: Math.round(20 * musicRoot.uiScale)
                anchors.topMargin: Math.round(14 * musicRoot.uiScale)
                anchors.bottomMargin: Math.round(12 * musicRoot.uiScale)
                spacing: Math.round(10 * musicRoot.uiScale)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(14 * musicRoot.uiScale)

                    // Icône note de musique vectorielle dans carré prune
                    Rectangle {
                        width: Math.max(32, Math.round(42 * musicRoot.uiScale))
                        height: width
                        radius: Math.round(12 * musicRoot.uiScale)
                        color: "#3F313D"

                        VectorIcon {
                            anchors.centerIn: parent
                            width: Math.round(parent.width * 0.44)
                            height: width
                            name: "music"
                            color: "#F2B8CC"
                            strokeWidth: 1.8
                        }
                    }

                    // Titre "Votre playlist à deux" + piste en cours
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(2 * musicRoot.uiScale)

                        Text {
                            text: Plasmoid.configuration.playlistTitle || "Votre playlist à deux"
                            font.family: "Inter"
                            font.pixelSize: Math.max(11, Math.round(14 * musicRoot.uiScale))
                            font.weight: Font.Medium
                            color: "#FAF5F7"
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            text: musicRoot.currentTrack
                            font.family: "Inter"
                            font.pixelSize: Math.max(9, Math.round(12 * musicRoot.uiScale))
                            color: "#9E8F98"
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    // Bouton Rond Rose Play/Pause vectoriel
                    Rectangle {
                        width: Math.max(28, Math.round(38 * musicRoot.uiScale))
                        height: width
                        radius: width / 2
                        color: playHover.containsMouse ? "#F8C8D9" : "#F2B8CC"

                        VectorIcon {
                            anchors.centerIn: parent
                            width: Math.round(parent.width * 0.42)
                            height: width
                            name: musicRoot.isPlaying ? "pause" : "play"
                            color: "#231A22"
                            strokeWidth: 2.0
                        }

                        MouseArea {
                            id: playHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                executable.exec("playerctl play-pause 2>/dev/null || (nohup " + musicRoot.detectedPlayerBin + " >/dev/null 2>&1 &)");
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

                // Pied de carte : Lecteur installé --- "Une bande-son pour nous."
                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: musicRoot.detectedPlayerLabel
                        font.family: "Inter"
                        font.pixelSize: Math.max(9, Math.round(11 * musicRoot.uiScale))
                        color: "#A898A1"
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: Plasmoid.configuration.playerTagline || "Une bande-son pour nous."
                        font.family: "Inter"
                        font.pixelSize: Math.max(9, Math.round(11 * musicRoot.uiScale))
                        color: "#A898A1"
                    }
                }
            }
        }
    }
}
