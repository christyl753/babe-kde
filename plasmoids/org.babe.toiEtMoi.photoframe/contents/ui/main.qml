import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: photoRoot

    Plasmoid.backgroundHints: "NoBackground"
    preferredRepresentation: fullRepresentation

    Layout.minimumWidth: 320
    Layout.minimumHeight: 410
    Layout.preferredWidth: 380
    Layout.preferredHeight: 465

    property string stateFilePath: StandardPaths.writableLocation(StandardPaths.GenericDataLocation) + "/babe-kde/state.json"
    property var albumPhotos: []
    property int currentIndex: 0
    property bool isPlaying: Plasmoid.configuration.autoPlaySlideshow
    property string googlePhotosAlbumTitle: ""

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
        var xhr = new XMLHttpRequest();
        xhr.open("GET", "file://" + stateFilePath, true);
        xhr.onreadystatechange = function() {
            if (xhr.readyState === XMLHttpRequest.DONE && (xhr.status === 200 || xhr.status === 0)) {
                try {
                    if (xhr.responseText && xhr.responseText.length > 0) {
                        var data = JSON.parse(xhr.responseText);
                        photoRoot.albumPhotos = data.photos || [];
                        photoRoot.googlePhotosAlbumTitle = (data.googlePhotos && data.googlePhotos.albumTitle) ? data.googlePhotos.albumTitle : "";
                        if (photoRoot.currentIndex >= photoRoot.albumPhotos.length) {
                            photoRoot.currentIndex = 0;
                        }
                    }
                } catch (e) {
                    console.warn("ToiEtMoi PhotoFrame: erreur lecture state.json", e);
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
        onTriggered: photoRoot.loadAlbumState()
    }

    Timer {
        id: slideTimer
        interval: Math.max(5, Plasmoid.configuration.slideshowIntervalSec || 15) * 1000
        running: photoRoot.isPlaying && photoRoot.albumPhotos.length > 1
        repeat: true
        onTriggered: photoRoot.nextPhoto()
    }

    FileDialog {
        id: quickAddDialog
        title: "Ajouter une photo à notre album"
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp)"]
        onAccepted: {
            var newEntry = {
                id: "local-" + Date.now(),
                localPath: selectedFile.toString().replace("file://", ""),
                caption: "Souvenir ajouté depuis le bureau",
                source: "local",
                dateLabel: "Aujourd'hui",
                isFavorite: true
            };
            var copy = photoRoot.albumPhotos.slice();
            copy.unshift(newEntry);
            photoRoot.albumPhotos = copy;
            photoRoot.currentIndex = 0;
        }
    }

    AlbumGalleryDialog {
        id: albumDialog
        photos: photoRoot.albumPhotos
        googlePhotosTitle: photoRoot.googlePhotosAlbumTitle
        onSelectPhotoIndex: function(idx) {
            photoRoot.currentIndex = idx;
        }
        onAddLocalPhotoRequested: quickAddDialog.open()
    }

    fullRepresentation: Item {
        anchors.fill: parent

        Rectangle {
            id: frameCard
            anchors.fill: parent
            radius: 26
            border.color: "#9A7E8B"
            border.width: 1

            gradient: Gradient {
                GradientStop { position: 0.0; color: "#7B616E" }
                GradientStop { position: 0.55; color: "#684F5C" }
                GradientStop { position: 1.0; color: "#4D3944" }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 24
                spacing: 10

                // En-tête : "LE PLUS BEAU DU DÉCOR" + badge nombre de photos / sources
                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: Plasmoid.configuration.cardKicker || "LE PLUS BEAU DU DÉCOR"
                        font.family: "Inter"
                        font.pixelSize: 10
                        font.letterSpacing: 2.0
                        font.weight: Font.Medium
                        color: "#E8D8E0"
                    }

                    Item { Layout.fillWidth: true }

                    // Pilule "Album perso" cliquable quand des photos sont présentes ou au survol
                    Rectangle {
                        visible: cardHover.hovered || photoRoot.albumPhotos.length > 0
                        height: 22
                        width: badgeRow.implicitWidth + 16
                        radius: 11
                        color: "#3F2E37"
                        border.color: "#8E7280"
                        border.width: 1

                        RowLayout {
                            id: badgeRow
                            anchors.centerIn: parent
                            spacing: 5
                            Text {
                                text: photoRoot.albumPhotos.length > 0
                                      ? (photoRoot.currentIndex + 1) + "/" + photoRoot.albumPhotos.length + " · Album"
                                      : "Album perso"
                                font.family: "Inter"
                                font.pixelSize: 10
                                color: "#F2B8CC"
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: albumDialog.open()
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                // Cadre Ovale Central ("Votre photo à deux — À AJOUTER" ou Diaporama)
                Item {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 216
                    Layout.preferredHeight: 274

                    Rectangle {
                        id: ovalContainer
                        anchors.fill: parent
                        radius: width / 2
                        color: "#6E5563"
                        border.color: "#A48896"
                        border.width: 1.2
                        clip: true

                        Image {
                            id: slideImage
                            anchors.fill: parent
                            anchors.margins: 2
                            source: photoRoot.currentPhoto() ? ("file://" + photoRoot.currentPhoto().localPath) : ""
                            fillMode: Image.PreserveAspectCrop
                            visible: status === Image.Ready
                            asynchronous: true
                            opacity: status === Image.Ready ? 1.0 : 0.0

                            Behavior on opacity {
                                NumberAnimation { duration: 400; easing.type: Easing.InOutQuad }
                            }
                        }

                        // Placeholder fidèle aux Maquettes 02 & 03 quand aucune photo n'est encore chargée
                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 12
                            visible: slideImage.status !== Image.Ready

                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                width: 36
                                height: 30
                                radius: 6
                                color: "transparent"
                                border.color: "#EADAE2"
                                border.width: 1.4
                                Text {
                                    anchors.centerIn: parent
                                    text: "🖼"
                                    font.pixelSize: 15
                                    color: "#FAF5F7"
                                }
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "Votre photo à deux"
                                font.family: "Inter"
                                font.pixelSize: 16
                                font.weight: Font.Medium
                                color: "#FAF5F7"
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "À AJOUTER"
                                font.family: "Inter"
                                font.pixelSize: 10
                                font.letterSpacing: 2.0
                                color: "#DBC8D1"
                            }
                        }

                        // Contrôles du diaporama discrets au survol
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 16
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 146
                            height: 32
                            radius: 16
                            color: "#CC241C24"
                            border.color: "#8E707E"
                            border.width: 1
                            visible: cardHover.hovered

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 6

                                Text {
                                    text: "‹"
                                    font.pixelSize: 18
                                    color: "#FAF5F7"
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: photoRoot.prevPhoto()
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: photoRoot.isPlaying ? "⏸" : "▶"
                                    font.pixelSize: 12
                                    color: "#F2B8CC"
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: photoRoot.isPlaying = !photoRoot.isPlaying
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: "⊞"
                                    font.pixelSize: 14
                                    color: "#FAF5F7"
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: albumDialog.open()
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: "›"
                                    font.pixelSize: 18
                                    color: "#FAF5F7"
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: photoRoot.nextPhoto()
                                    }
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            z: -1
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (photoRoot.albumPhotos.length === 0) {
                                    quickAddDialog.open();
                                } else {
                                    albumDialog.open();
                                }
                            }
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                // Titre éditorial en Serif : "Nous, tout simplement."
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Plasmoid.configuration.cardTitle || "Nous, tout simplement."
                    font.family: "Playfair Display"
                    font.pixelSize: 25
                    color: "#FAF5F7"
                }

                // Sous-titre ou légende de la photo actuelle
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: (photoRoot.currentPhoto() && photoRoot.currentPhoto().caption)
                          ? photoRoot.currentPhoto().caption
                          : (Plasmoid.configuration.cardSubtitle || "Notre petit coin à nous.")
                    font.family: "Inter"
                    font.pixelSize: 13
                    color: "#DFCFD7"
                    elide: Text.ElideRight
                    Layout.maximumWidth: parent.width - 20
                }
            }

            HoverHandler {
                id: cardHover
            }
        }
    }
}
