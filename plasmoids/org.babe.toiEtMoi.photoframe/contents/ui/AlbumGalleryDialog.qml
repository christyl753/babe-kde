import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2

QQC2.Popup {
    id: galleryPopup
    modal: true
    focus: true
    width: 720
    height: 520
    anchors.centerIn: QQC2.Overlay.overlay
    padding: 0

    property var photos: []
    property string googlePhotosTitle: ""
    property string activeFilter: "all" // "all" | "app" | "gphotos" | "local"

    signal selectPhotoIndex(int idx)
    signal addLocalPhotoRequested()

    function filteredPhotos() {
        var result = [];
        for (var i = 0; i < photos.length; i++) {
            var p = photos[i];
            if (activeFilter === "all" || p.source === activeFilter) {
                result.push({ item: p, originalIndex: i });
            }
        }
        return result;
    }

    background: Rectangle {
        radius: 24
        color: "#1B171E"
        border.color: "#52404B"
        border.width: 1
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 24
        spacing: 16

        // En-tête de la galerie Album Perso
        RowLayout {
            Layout.fillWidth: true

            ColumnLayout {
                spacing: 3
                Text {
                    text: "Notre album souvenirs"
                    font.family: "Playfair Display"
                    font.pixelSize: 26
                    color: "#FAF5F7"
                }
                Text {
                    text: galleryPopup.googlePhotosTitle
                          ? ("Synchronisé avec l'app mobile, le dossier Images et Google Photos (" + galleryPopup.googlePhotosTitle + ")")
                          : "Photos synchronisées depuis l'application mobile, Google Photos et ~/Images/Nos souvenirs"
                    font.family: "Inter"
                    font.pixelSize: 12
                    color: "#B5A4AE"
                }
            }

            Item { Layout.fillWidth: true }

            // Bouton Ajouter une photo locale
            Rectangle {
                width: 150
                height: 36
                radius: 11
                color: "#F2B8CC"

                Text {
                    anchors.centerIn: parent
                    text: "+ Ajouter une photo"
                    font.family: "Inter"
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: "#231A22"
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: galleryPopup.addLocalPhotoRequested()
                }
            }

            // Bouton Fermer
            Rectangle {
                width: 36
                height: 36
                radius: 11
                color: "#2C242F"
                Text {
                    anchors.centerIn: parent
                    text: "✕"
                    font.pixelSize: 14
                    color: "#FAF5F7"
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: galleryPopup.close()
                }
            }
        }

        // Filtres par source : Toutes / App Mobile / Google Photos / Dossier Local
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Repeater {
                model: [
                    { key: "all", label: "Toutes (" + galleryPopup.photos.length + ")" },
                    { key: "app", label: "📱 App Mobile" },
                    { key: "gphotos", label: "☁️ Google Photos" },
                    { key: "local", label: "📁 Dossier Images" }
                ]

                Rectangle {
                    height: 32
                    width: filterLabel.implicitWidth + 24
                    radius: 10
                    color: galleryPopup.activeFilter === modelData.key ? "#F2B8CC" : "#27212B"
                    border.color: "#3E3342"
                    border.width: 1

                    Text {
                        id: filterLabel
                        anchors.centerIn: parent
                        text: modelData.label
                        font.family: "Inter"
                        font.pixelSize: 12
                        font.weight: galleryPopup.activeFilter === modelData.key ? Font.DemiBold : Font.Normal
                        color: galleryPopup.activeFilter === modelData.key ? "#231A22" : "#D6C5CE"
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: galleryPopup.activeFilter = modelData.key
                    }
                }
            }
        }

        // Grille des photos de l'album
        GridView {
            id: grid
            Layout.fillWidth: true
            Layout.fillHeight: true
            cellWidth: 215
            cellHeight: 185
            clip: true
            model: galleryPopup.filteredPhotos()

            delegate: Item {
                width: 205
                height: 175

                Rectangle {
                    anchors.fill: parent
                    radius: 16
                    color: "#27212B"
                    border.color: "#453743"
                    border.width: 1
                    clip: true

                    Image {
                        anchors.fill: parent
                        source: "file://" + modelData.item.localPath
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 46
                        color: "#CC1B171E"

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 1
                            Text {
                                text: modelData.item.caption || "Notre souvenir"
                                font.family: "Inter"
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                color: "#FAF5F7"
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text {
                                text: (modelData.item.source === "gphotos" ? "Google Photos · " : (modelData.item.source === "app" ? "App mobile · " : "Local · ")) + (modelData.item.dateLabel || "")
                                font.family: "Inter"
                                font.pixelSize: 10
                                color: "#F2B8CC"
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            galleryPopup.selectPhotoIndex(modelData.originalIndex)
                            galleryPopup.close()
                        }
                    }
                }
            }
        }
    }
}
