import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

Item {
    id: menuRoot

    property string favoritePhotoUrl: ""
    property var syncedPhotos: []
    property string activeTab: "favorites" // "favorites" | "all"
    property string searchQuery: ""
    property int currentSlideIndex: 0

    signal closeRequested()

    P5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) {
            disconnectSource(source)
        }
        function exec(cmd) {
            connectSource(cmd)
        }
    }

    // Rotation douce du diaporama dans l'ovale du menu si plusieurs photos sont présentes
    Timer {
        interval: 12000
        running: Plasmoid.configuration.useSlideshowInMenu && menuRoot.syncedPhotos.length > 1
        repeat: true
        onTriggered: {
            menuRoot.currentSlideIndex = (menuRoot.currentSlideIndex + 1) % menuRoot.syncedPhotos.length
            var item = menuRoot.syncedPhotos[menuRoot.currentSlideIndex]
            if (item && item.localPath) {
                menuRoot.favoritePhotoUrl = "file://" + item.localPath
            }
        }
    }

    FileDialog {
        id: photoPicker
        title: "Choisir votre photo préférée"
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp)"]
        onAccepted: {
            menuRoot.favoritePhotoUrl = selectedFile.toString()
            Plasmoid.configuration.favoritePhotoPath = selectedFile.toString()
        }
    }

    // Modèle des 6 applications favorites (Maquette 01) + applications complémentaires pour "Toutes les applications"
    property var favoriteApps: [
        { title: "Navigateur", subtitle: "Firefox", command: "firefox", iconSymbol: "🌐", accentColor: "#C5B4E3", isFavorite: true },
        { title: "Fichiers", subtitle: "Dolphin", command: "dolphin", iconSymbol: "📁", accentColor: "#E8C187", isFavorite: true },
        { title: "Terminal", subtitle: "Konsole", command: "konsole", iconSymbol: ">_", accentColor: "#A3D9B8", isFavorite: true },
        { title: "Musique", subtitle: "Elisa", command: "elisa", iconSymbol: "♫", accentColor: "#F2B8CC", isFavorite: true },
        { title: "Photos", subtitle: "Gwenview", command: "gwenview", iconSymbol: "🖼", accentColor: "#A7C7E7", isFavorite: true },
        { title: "Réglages", subtitle: "Système", command: "systemsettings", iconSymbol: "🎛", accentColor: "#DCD2D8", isFavorite: true },
        { title: "Éditeur", subtitle: "Kate", command: "kate", iconSymbol: "✎", accentColor: "#F2B8CC", isFavorite: false },
        { title: "Moniteur", subtitle: "Système KDE", command: "plasma-systemmonitor", iconSymbol: "📈", accentColor: "#A3D9B8", isFavorite: false },
        { title: "Capture", subtitle: "Spectacle", command: "spectacle", iconSymbol: "📷", accentColor: "#C5B4E3", isFavorite: false }
    ]

    function filteredApps() {
        var list = [];
        var q = menuRoot.searchQuery.trim().toLowerCase();
        for (var i = 0; i < favoriteApps.length; i++) {
            var app = favoriteApps[i];
            if (q.length > 0) {
                if (app.title.toLowerCase().indexOf(q) !== -1 || app.subtitle.toLowerCase().indexOf(q) !== -1) {
                    list.push(app);
                }
            } else if (menuRoot.activeTab === "all" || app.isFavorite) {
                list.push(app);
            }
        }
        return list;
    }

    Rectangle {
        anchors.fill: parent
        radius: 26
        color: "#1B171E"
        border.color: "#362C36"
        border.width: 1

        RowLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 26

            // =================================================================
            // COLONNE GAUCHE : "NOTRE ESPACE — Toi & moi" (Maquette 01)
            // =================================================================
            Rectangle {
                Layout.preferredWidth: 264
                Layout.fillHeight: true
                radius: 20
                border.color: "#6E5462"
                border.width: 1

                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#684C5A" }
                    GradientStop { position: 0.55; color: "#4D3844" }
                    GradientStop { position: 1.0; color: "#342731" }
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 24
                    spacing: 14

                    // En-tête : NOTRE ESPACE + Cœur
                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "NOTRE ESPACE"
                            font.family: "Inter"
                            font.pixelSize: 11
                            font.letterSpacing: 2.2
                            font.weight: Font.Medium
                            color: "#DECBD4"
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: "♡"
                            font.pixelSize: 20
                            color: "#F2B8CC"
                        }
                    }

                    Item { Layout.preferredHeight: 6 }

                    // Cadre Ovale Photo Préférée
                    Item {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 205
                        Layout.preferredHeight: 275

                        Rectangle {
                            id: ovalFrame
                            anchors.fill: parent
                            radius: width / 2
                            color: "#523C48"
                            border.color: "#8A6D7B"
                            border.width: 1.2
                            clip: true

                            Image {
                                id: favPhoto
                                anchors.fill: parent
                                anchors.margins: 2
                                source: menuRoot.favoritePhotoUrl
                                fillMode: Image.PreserveAspectCrop
                                visible: status === Image.Ready
                                asynchronous: true
                            }

                            // État par défaut ("Votre photo préférée, ici. — À PERSONNALISER")
                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 12
                                visible: favPhoto.status !== Image.Ready

                                Rectangle {
                                    Layout.alignment: Qt.AlignHCenter
                                    width: 38
                                    height: 32
                                    radius: 7
                                    color: "transparent"
                                    border.color: "#E5C6D3"
                                    border.width: 1.5
                                    Text {
                                        anchors.centerIn: parent
                                        text: "🖼"
                                        font.pixelSize: 16
                                        color: "#F2B8CC"
                                    }
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "Votre photo\npréférée, ici."
                                    horizontalAlignment: Text.AlignHCenter
                                    font.family: "Inter"
                                    font.pixelSize: 17
                                    font.weight: Font.Medium
                                    color: "#FAF5F7"
                                    lineHeight: 1.25
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "À PERSONNALISER"
                                    font.family: "Inter"
                                    font.pixelSize: 10
                                    font.letterSpacing: 2.0
                                    color: "#C9B4BE"
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                hoverEnabled: true
                                onClicked: photoPicker.open()
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    // Signature "Toi & moi" en Serif
                    Text {
                        text: Plasmoid.configuration.coupleTitle || "Toi & moi"
                        font.family: "Playfair Display"
                        font.pixelSize: 38
                        color: "#FAF5F7"
                    }

                    Text {
                        text: Plasmoid.configuration.coupleSubtitle || "Notre petit univers."
                        font.family: "Inter"
                        font.pixelSize: 15
                        color: "#D9C7D0"
                    }

                    Item { Layout.preferredHeight: 6 }

                    Text {
                        text: "Un bureau qui nous ressemble."
                        font.family: "Inter"
                        font.pixelSize: 12
                        color: "#B4A0AA"
                    }
                }
            }

            // =================================================================
            // COLONNE DROITE : "Bienvenue chez nous." (Maquette 01)
            // =================================================================
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.topMargin: 12
                Layout.bottomMargin: 8
                Layout.rightMargin: 12
                spacing: 16

                // Titre & Sous-titre
                ColumnLayout {
                    spacing: 4
                    Text {
                        text: "Bienvenue chez nous."
                        font.family: "Inter"
                        font.pixelSize: 28
                        font.weight: Font.DemiBold
                        color: "#FAF5F7"
                    }
                    Text {
                        text: "Tes essentiels, un peu de nous en plus."
                        font.family: "Inter"
                        font.pixelSize: 14
                        color: "#A899A2"
                    }
                }

                // Barre de recherche ("Rechercher une application... [Meta / ⌘]")
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 48
                    radius: 14
                    color: "#231E27"
                    border.color: searchInput.activeFocus ? "#F2B8CC" : "#38303B"
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 12
                        spacing: 10

                        Text {
                            text: "🔍"
                            font.pixelSize: 15
                            color: "#B5A4AE"
                        }

                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            color: "#FAF5F7"
                            font.family: "Inter"
                            font.pixelSize: 14
                            clip: true
                            onTextChanged: menuRoot.searchQuery = text

                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                text: "Rechercher une application..."
                                color: "#8E7F88"
                                font.family: "Inter"
                                font.pixelSize: 14
                                visible: !searchInput.text && !searchInput.activeFocus
                            }
                        }

                        Rectangle {
                            width: 44
                            height: 26
                            radius: 7
                            color: "#322B36"
                            Text {
                                anchors.centerIn: parent
                                text: "Meta"
                                font.family: "Inter"
                                font.pixelSize: 11
                                color: "#C6B6BF"
                            }
                        }
                    }
                }

                // Onglets : [♡ Favoris]   Toutes les applications >
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 14

                    Rectangle {
                        width: 118
                        height: 36
                        radius: 11
                        color: menuRoot.activeTab === "favorites" ? "#F2B8CC" : "#27212B"

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 7
                            Text {
                                text: "♡"
                                font.pixelSize: 14
                                color: menuRoot.activeTab === "favorites" ? "#231A22" : "#F2B8CC"
                            }
                            Text {
                                text: "Favoris"
                                font.family: "Inter"
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                color: menuRoot.activeTab === "favorites" ? "#231A22" : "#FAF5F7"
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: menuRoot.activeTab = "favorites"
                        }
                    }

                    Rectangle {
                        width: 170
                        height: 36
                        radius: 11
                        color: menuRoot.activeTab === "all" ? "#322A37" : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "Toutes les applications"
                            font.family: "Inter"
                            font.pixelSize: 13
                            color: menuRoot.activeTab === "all" ? "#FAF5F7" : "#C4B4BD"
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: menuRoot.activeTab = (menuRoot.activeTab === "all" ? "favorites" : "all")
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "›"
                        font.pixelSize: 20
                        color: "#B5A4AE"
                    }
                }

                // Grille 3x2 des cartes d'applications
                GridLayout {
                    Layout.fillWidth: true
                    columns: 3
                    columnSpacing: 12
                    rowSpacing: 12

                    Repeater {
                        model: menuRoot.filteredApps()

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 82
                            radius: 16
                            color: appHover.containsMouse ? "#2D2632" : "#241F28"
                            border.color: appHover.containsMouse ? "#564552" : "#302935"
                            border.width: 1

                            Behavior on color { ColorAnimation { duration: 120 } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 16
                                anchors.rightMargin: 14
                                spacing: 12

                                Rectangle {
                                    width: 34
                                    height: 34
                                    radius: 9
                                    color: "transparent"
                                    border.color: modelData.accentColor
                                    border.width: 1.4

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.iconSymbol
                                        font.pixelSize: 14
                                        color: modelData.accentColor
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text {
                                        text: modelData.title
                                        font.family: "Inter"
                                        font.pixelSize: 14
                                        font.weight: Font.Medium
                                        color: "#FAF5F7"
                                    }
                                    Text {
                                        text: modelData.subtitle
                                        font.family: "Inter"
                                        font.pixelSize: 12
                                        color: "#9A8B94"
                                    }
                                }
                            }

                            MouseArea {
                                id: appHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    executable.exec(modelData.command)
                                    menuRoot.closeRequested()
                                }
                            }
                        }
                    }
                }

                // Section "À RETROUVER / Récents" -> "Nos souvenirs · Dossier Images"
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    Text {
                        text: "À RETROUVER"
                        font.family: "Inter"
                        font.pixelSize: 11
                        font.letterSpacing: 1.8
                        color: "#9D8E97"
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "Récents"
                        font.family: "Inter"
                        font.pixelSize: 12
                        color: "#9D8E97"
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 64
                    radius: 16
                    color: souvenirsHover.containsMouse ? "#2D2532" : "#241F28"
                    border.color: "#322A36"
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 18
                        spacing: 14

                        Rectangle {
                            width: 38
                            height: 38
                            radius: 10
                            color: "#362B37"
                            Text {
                                anchors.centerIn: parent
                                text: "🖼"
                                font.pixelSize: 16
                                color: "#F2B8CC"
                            }
                        }

                        ColumnLayout {
                            spacing: 2
                            Text {
                                text: "Nos souvenirs"
                                font.family: "Inter"
                                font.pixelSize: 14
                                font.weight: Font.Medium
                                color: "#FAF5F7"
                            }
                            Text {
                                text: "Dossier Images · " + (menuRoot.syncedPhotos.length > 0 ? menuRoot.syncedPhotos.length + " photos synchronisées" : "Ouvrir notre album")
                                font.family: "Inter"
                                font.pixelSize: 12
                                color: "#9A8B94"
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: "›"
                            font.pixelSize: 20
                            color: "#B5A4AE"
                        }
                    }

                    MouseArea {
                        id: souvenirsHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            executable.exec("xdg-open \"" + (Plasmoid.configuration.souvenirsFolder || "$HOME/Images") + "\"")
                            menuRoot.closeRequested()
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                // Séparateur fin
                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: "#2E2732"
                }

                // Barre inférieure : "• Notre session Plasma" + Boutons Verrouiller / Veille / Éteindre
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        width: 8
                        height: 8
                        radius: 4
                        color: "#A3D9B8"
                    }

                    ColumnLayout {
                        spacing: 1
                        Text {
                            text: "Notre session"
                            font.family: "Inter"
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            color: "#FAF5F7"
                        }
                        Text {
                            text: "Plasma"
                            font.family: "Inter"
                            font.pixelSize: 11
                            color: "#8E7F88"
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Bouton Verrouiller
                    Rectangle {
                        width: 40
                        height: 40
                        radius: 11
                        color: lockArea.containsMouse ? "#342C3A" : "#27222C"
                        Text {
                            anchors.centerIn: parent
                            text: "🔒"
                            font.pixelSize: 14
                            color: "#E8DCE2"
                        }
                        MouseArea {
                            id: lockArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: executable.exec("loginctl lock-session")
                        }
                    }

                    // Bouton Veille
                    Rectangle {
                        width: 40
                        height: 40
                        radius: 11
                        color: sleepArea.containsMouse ? "#342C3A" : "#27222C"
                        Text {
                            anchors.centerIn: parent
                            text: "☾"
                            font.pixelSize: 16
                            color: "#E8DCE2"
                        }
                        MouseArea {
                            id: sleepArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: executable.exec("systemctl suspend")
                        }
                    }

                    // Bouton Éteindre (accentué prune/rose)
                    Rectangle {
                        width: 40
                        height: 40
                        radius: 11
                        color: powerArea.containsMouse ? "#563B48" : "#3E2C36"
                        Text {
                            anchors.centerIn: parent
                            text: "⏻"
                            font.pixelSize: 16
                            color: "#F2B8CC"
                        }
                        MouseArea {
                            id: powerArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: executable.exec("qdbus org.kde.LogoutPrompt /LogoutPrompt promptAll")
                        }
                    }
                }
            }
        }
    }
}
