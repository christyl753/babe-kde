import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    activationTogglesExpanded: true

    switchWidth: Kirigami.Units.gridUnit * 32
    switchHeight: Kirigami.Units.gridUnit * 24

    property string favoritePhotoUrl: Plasmoid.configuration.favoritePhotoPath || ""
    property string lastSyncedFavId: ""
    property color palAccent: "#F2B8CC"
    property color palAccentHover: "#F8C9D9"
    property color palAccentText: "#221A23"

    P5Support.DataSource {
        id: stateReader
        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) {
            var raw = (data["stdout"] || "").trim();
            if (raw.length > 0) {
                try {
                    var parsed = JSON.parse(raw);
                    if (source.indexOf("BABE_PALETTE") !== -1) {
                        if (parsed.accent) root.palAccent = parsed.accent;
                        if (parsed.accentHover) root.palAccentHover = parsed.accentHover;
                        if (parsed.accentText) root.palAccentText = parsed.accentText;
                    } else if (parsed.favoritePhoto && parsed.favoritePhoto.localPath) {
                        var incomingId = parsed.favoritePhoto.id || parsed.favoritePhoto.localPath;
                        if (!root.favoritePhotoUrl || incomingId !== root.lastSyncedFavId) {
                            root.lastSyncedFavId = incomingId;
                            root.favoritePhotoUrl = "file://" + parsed.favoritePhoto.localPath;
                            Plasmoid.configuration.favoritePhotoPath = root.favoritePhotoUrl;
                        }
                    }
                } catch (e) {}
            }
            disconnectSource(source);
        }
    }

    function reloadSharedState() {
        stateReader.connectSource("cat \"${XDG_DATA_HOME:-$HOME/.local/share}/babe-kde/state.json\" 2>/dev/null # BABE_STATE");
        stateReader.connectSource("cat \"${XDG_DATA_HOME:-$HOME/.local/share}/babe-kde/theme-palette.json\" 2>/dev/null # BABE_PALETTE");
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.reloadSharedState()
    }

    // Bouton icône cœur dans le dock inférieur (harmonisé en temps réel)
    compactRepresentation: Item {
        Layout.minimumWidth: 38
        Layout.minimumHeight: 38
        Layout.preferredWidth: 38
        Layout.preferredHeight: 38
        Layout.maximumWidth: 42
        Layout.maximumHeight: 42

        Rectangle {
            id: heartBadge
            anchors.centerIn: parent
            width: 34
            height: 34
            radius: 10
            color: mouseArea.containsMouse || root.expanded ? root.palAccentHover : root.palAccent
            border.color: "#80FFFFFF"
            border.width: 1

            Behavior on color {
                ColorAnimation { duration: 280 }
            }

            VectorIcon {
                anchors.centerIn: parent
                width: 17
                height: 17
                name: "heart"
                color: root.palAccentText
                strokeWidth: 2.0
            }
        }

        MouseArea {
            id: mouseArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.expanded = !root.expanded
        }
    }

    fullRepresentation: FullRepresentation {
        Layout.minimumWidth: 820
        Layout.minimumHeight: 560
        Layout.preferredWidth: 860
        Layout.preferredHeight: 590
        isMenuOpen: root.expanded
        favoritePhotoUrl: root.favoritePhotoUrl
        onFavoritePhotoSelected: function(fileUrl) {
            root.favoritePhotoUrl = fileUrl;
            Plasmoid.configuration.favoritePhotoPath = fileUrl;
        }
        onCloseRequested: root.expanded = false
    }
}
