import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    switchWidth: Kirigami.Units.gridUnit * 28
    switchHeight: Kirigami.Units.gridUnit * 22

    property string stateFilePath: StandardPaths.writableLocation(StandardPaths.GenericDataLocation) + "/babe-kde/state.json"
    property string favoritePhotoUrl: Plasmoid.configuration.favoritePhotoPath || ""
    property var syncedPhotos: []

    function reloadSharedState() {
        var xhr = new XMLHttpRequest();
        xhr.open("GET", "file://" + stateFilePath, true);
        xhr.onreadystatechange = function() {
            if (xhr.readyState === XMLHttpRequest.DONE && (xhr.status === 200 || xhr.status === 0)) {
                try {
                    if (xhr.responseText && xhr.responseText.length > 0) {
                        var data = JSON.parse(xhr.responseText);
                        if (data.favoritePhoto && data.favoritePhoto.localPath) {
                            root.favoritePhotoUrl = "file://" + data.favoritePhoto.localPath;
                        } else if (data.photos && data.photos.length > 0) {
                            root.favoritePhotoUrl = "file://" + data.photos[0].localPath;
                        }
                        root.syncedPhotos = data.photos || [];
                    }
                } catch (e) {
                    console.warn("ToiEtMoi Launcher: impossible de parser state.json", e);
                }
            }
        };
        xhr.send();
    }

    Timer {
        interval: 4000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.reloadSharedState()
    }

    // Bouton icône cœur rose poudré dans la barre des tâches (Maquettes 02 & 03)
    compactRepresentation: Item {
        Layout.minimumWidth: 38
        Layout.minimumHeight: 38
        Layout.preferredWidth: 38
        Layout.preferredHeight: 38

        Rectangle {
            id: heartBadge
            anchors.centerIn: parent
            width: 34
            height: 34
            radius: 10
            color: mouseArea.containsMouse || root.expanded ? "#F7C8D8" : "#F2B8CC"
            border.color: "#FFE3ED"
            border.width: 1

            Behavior on color {
                ColorAnimation { duration: 150 }
            }

            Text {
                anchors.centerIn: parent
                text: "♡"
                font.pixelSize: 18
                font.bold: true
                color: "#221A23"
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
        Layout.minimumWidth: 880
        Layout.minimumHeight: 590
        Layout.preferredWidth: 900
        Layout.preferredHeight: 610
        favoritePhotoUrl: root.favoritePhotoUrl
        syncedPhotos: root.syncedPhotos
        onCloseRequested: root.expanded = false
    }
}
