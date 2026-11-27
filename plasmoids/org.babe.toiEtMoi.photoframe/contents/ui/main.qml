import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.taskmanager as TaskManager

PlasmoidItem {
    id: photoRoot

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    Layout.minimumWidth: 220
    Layout.minimumHeight: 260
    Layout.preferredWidth: 370
    Layout.preferredHeight: 440

    TaskManager.VirtualDesktopInfo {
        id: virtualDesktopInfo
    }

    readonly property bool onPrimarySpace: !Plasmoid.configuration.onlyOnFirstDesktop
        || !virtualDesktopInfo.desktopIds
        || virtualDesktopInfo.desktopIds.length <= 1
        || virtualDesktopInfo.currentDesktop === virtualDesktopInfo.desktopIds[0]

    readonly property real uiScale: Math.max(0.56, Math.min(1.22, Math.min(width / 365.0, height / 435.0)))
    readonly property string serifFont: Qt.fontFamilies().indexOf("Playfair Display") !== -1
        ? "Playfair Display"
        : (Qt.fontFamilies().indexOf("C059") !== -1 ? "C059" : "Noto Serif")

    property var albumPhotos: []
    property int currentIndex: 0

    P5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) {
            if (source.indexOf("BABE_READ_PHOTOS") !== -1) {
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
        if (albumPhotos && albumPhotos.length > 0 && currentIndex >= 0 && currentIndex < albumPhotos.length) {
            return albumPhotos[currentIndex];
        }
        return null;
    }

    function nextPhoto() {
        if (albumPhotos.length > 1) {
            currentIndex = (currentIndex + 1) % albumPhotos.length;
        }
    }

    function prevPhoto() {
        if (albumPhotos.length > 1) {
            currentIndex = (currentIndex - 1 + albumPhotos.length) % albumPhotos.length;
        }
    }

    function loadAlbumState() {
        executable.exec("cat \"${XDG_DATA_HOME:-$HOME/.local/share}/babe-kde/state.json\" 2>/dev/null # BABE_READ_PHOTOS");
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

    // Copie réelle dans ~/Images/Nos souvenirs et sauvegarde immédiate dans state.json
    FileDialog {
        id: addPhotoDialog
        title: "Ajouter une photo à vos souvenirs"
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp)"]
        onAccepted: {
            var scriptPath = Qt.resolvedUrl("../scripts/save_photo.py").toString().replace("file://", "");
            var escaped = selectedFile.toString().replace(/'/g, "'\\''");
            executable.exec("python3 \"" + scriptPath + "\" '" + escaped + "'");
            photoRoot.currentIndex = 0;
        }
    }

    fullRepresentation: Item {
        anchors.fill: parent
        visible: photoRoot.onPrimarySpace
        opacity: photoRoot.onPrimarySpace ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation { duration: 180 }
        }

        Rectangle {
            anchors.fill: parent
            radius: Math.round(26 * photoRoot.uiScale)
            border.color: "#9A7E8B"
            border.width: 1
            clip: true

            gradient: Gradient {
                GradientStop { position: 0.0; color: "#7B616E" }
                GradientStop { position: 0.55; color: "#684F5C" }
                GradientStop { position: 1.0; color: "#4D3944" }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Math.round(24 * photoRoot.uiScale)
                spacing: Math.round(8 * photoRoot.uiScale)

                // En-tête épuré fidèle aux Maquettes 02 & 03 (zéro badge parasite au survol)
                Text {
                    text: Plasmoid.configuration.cardKicker || "LE PLUS BEAU DU DÉCOR"
                    font.family: "Inter"
                    font.pixelSize: Math.max(8, Math.round(10 * photoRoot.uiScale))
                    font.letterSpacing: 2.0
                    font.weight: Font.Medium
                    color: "#E8D8E0"
                }

                Item { Layout.fillHeight: true }

                // Cadre Ovale Central ("Votre photo à deux — À AJOUTER" ou Photo)
                Item {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: Math.round(212 * photoRoot.uiScale)
                    Layout.preferredHeight: Math.round(266 * photoRoot.uiScale)

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: "#6E5563"
                        border.color: ovalArea.containsMouse ? "#C9AEBC" : "#A48896"
                        border.width: 1.2
                        clip: true

                        Behavior on border.color {
                            ColorAnimation { duration: 150 }
                        }

                        Image {
                            id: slideImage
                            anchors.fill: parent
                            anchors.margins: 2
                            source: photoRoot.currentPhoto() ? ("file://" + photoRoot.currentPhoto().localPath) : ""
                            fillMode: Image.PreserveAspectCrop
                            visible: status === Image.Ready
                            asynchronous: true
                        }

                        // Placeholder exact des Maquettes 02 & 03 (icône vectorielle fine, aucun émoji coloré)
                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: Math.round(12 * photoRoot.uiScale)
                            visible: slideImage.status !== Image.Ready

                            VectorIcon {
                                Layout.alignment: Qt.AlignHCenter
                                width: Math.max(20, Math.round(28 * photoRoot.uiScale))
                                height: width
                                name: "image"
                                color: "#FAF5F7"
                                strokeWidth: 1.5
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "Votre photo à deux"
                                font.family: "Inter"
                                font.pixelSize: Math.max(12, Math.round(16 * photoRoot.uiScale))
                                font.weight: Font.Medium
                                color: "#FAF5F7"
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "À AJOUTER"
                                font.family: "Inter"
                                font.pixelSize: Math.max(8, Math.round(10 * photoRoot.uiScale))
                                font.letterSpacing: 2.0
                                color: "#DBC8D1"
                            }
                        }

                        MouseArea {
                            id: ovalArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: addPhotoDialog.open()
                            onWheel: function(wheel) {
                                if (wheel.angleDelta.y > 0) {
                                    photoRoot.prevPhoto();
                                } else if (wheel.angleDelta.y < 0) {
                                    photoRoot.nextPhoto();
                                }
                            }
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                // Titre éditorial en Serif : "Nous, tout simplement." + Sous-titre
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(4 * photoRoot.uiScale)

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Plasmoid.configuration.cardTitle || "Nous, tout simplement."
                        font.family: photoRoot.serifFont
                        font.pixelSize: Math.max(16, Math.round(25 * photoRoot.uiScale))
                        color: "#FAF5F7"
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: (photoRoot.currentPhoto() && photoRoot.currentPhoto().caption)
                              ? photoRoot.currentPhoto().caption
                              : (Plasmoid.configuration.cardSubtitle || "Notre petit coin à nous.")
                        font.family: "Inter"
                        font.pixelSize: Math.max(10, Math.round(13 * photoRoot.uiScale))
                        color: "#DFCFD7"
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignHCenter
                        Layout.fillWidth: true
                    }
                }
            }
        }
    }
}
