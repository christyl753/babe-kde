import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtQuick.Effects
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

Item {
    id: menuRoot

    property bool isMenuOpen: false
    property string favoritePhotoUrl: ""
    property string activeTab: "favorites" // "favorites" | "all"
    property string searchQuery: ""
    property bool editingTitle: false

    // Palette dynamique transmise en temps réel par launcher/main.qml
    property color palCardBg: "#1B171E"
    property color palCardBgAlt: "#241F28"
    property color palCardBorder: "#362C36"
    property color palPillBg: "#362B37"
    property color palPillHover: "#463748"
    property color palAccent: "#F2B8CC"
    property color palAccentHover: "#F8C9D9"
    property color palAccentText: "#221A23"
    property color palTextSecondary: "#A899A2"

    // Applications détectées dynamiquement sur le système Linux / Nobara
    property string detectedBrowserName: "Firefox"
    property string detectedBrowserCmd: "firefox"
    property string detectedMusicName: "Elisa"
    property string detectedMusicCmd: "elisa"
    property string detectedPhotoName: "Gwenview"
    property string detectedPhotoCmd: "gwenview"
    property var systemApps: []

    signal closeRequested()
    signal favoritePhotoSelected(string fileUrl)

    onIsMenuOpenChanged: {
        if (isMenuOpen) {
            searchInput.text = "";
            menuRoot.searchQuery = "";
            menuRoot.activeTab = "favorites";
            focusTimer.restart();
        }
    }

    Timer {
        id: focusTimer
        interval: 60
        repeat: false
        onTriggered: searchInput.forceActiveFocus()
    }

    P5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) {
            if (source.indexOf("BABE_SCAN_APPS") !== -1) {
                var out = (data["stdout"] || "").trim();
                if (out.length > 0) {
                    try {
                        var parsed = JSON.parse(out);
                        if (parsed.browser) {
                            menuRoot.detectedBrowserName = parsed.browser.name;
                            menuRoot.detectedBrowserCmd = parsed.browser.cmd;
                        }
                        if (parsed.music) {
                            menuRoot.detectedMusicName = parsed.music.name;
                            menuRoot.detectedMusicCmd = parsed.music.cmd;
                        }
                        if (parsed.photo) {
                            menuRoot.detectedPhotoName = parsed.photo.name;
                            menuRoot.detectedPhotoCmd = parsed.photo.cmd;
                        }
                        if (parsed.apps) {
                            menuRoot.systemApps = parsed.apps;
                        }
                    } catch (e) {
                        console.warn("ToiEtMoi Launcher: erreur lecture catalogue apps", e);
                    }
                }
            }
            disconnectSource(source);
        }
        function exec(cmd) {
            connectSource(cmd);
        }
    }

    function scanSystemApplications() {
        var scriptPath = Qt.resolvedUrl("../scripts/scan_apps.py").toString().replace("file://", "");
        executable.exec("python3 \"" + scriptPath + "\" # BABE_SCAN_APPS");
    }

    Component.onCompleted: {
        scanSystemApplications();
    }

    function persistFavoritePhoto(fileUrl) {
        menuRoot.favoritePhotoSelected(fileUrl);
        var scriptPath = Qt.resolvedUrl("../scripts/save_favorite.py").toString().replace("file://", "");
        var escaped = fileUrl.replace(/'/g, "'\\''");
        executable.exec("python3 \"" + scriptPath + "\" '" + escaped + "'");
    }

    FileDialog {
        id: photoPicker
        title: "Choisir votre photo préférée"
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp)"]
        onAccepted: {
            menuRoot.persistFavoritePhoto(selectedFile.toString());
        }
    }

    function favoriteCards() {
        return [
            { title: "Navigateur", subtitle: menuRoot.detectedBrowserName, command: menuRoot.detectedBrowserCmd, iconName: "globe", accentColor: "#C5B4E3" },
            { title: "Fichiers", subtitle: "Dolphin", command: "dolphin", iconName: "folder", accentColor: "#E8C187" },
            { title: "Terminal", subtitle: "Konsole", command: "konsole", iconName: "terminal", accentColor: "#A3D9B8" },
            { title: "Musique", subtitle: menuRoot.detectedMusicName, command: menuRoot.detectedMusicCmd, iconName: "music", accentColor: "#F2B8CC" },
            { title: "Photos", subtitle: menuRoot.detectedPhotoName, command: menuRoot.detectedPhotoCmd, iconName: "image", accentColor: "#A7C7E7" },
            { title: "Réglages", subtitle: "Système", command: "systemsettings", iconName: "sliders", accentColor: "#DCD2D8" }
        ];
    }

    function filteredSystemApps() {
        var q = menuRoot.searchQuery.trim().toLowerCase();
        if (q.length === 0) {
            return menuRoot.systemApps;
        }
        var res = [];
        for (var i = 0; i < menuRoot.systemApps.length; i++) {
            var a = menuRoot.systemApps[i];
            if (a.title.toLowerCase().indexOf(q) !== -1 || a.subtitle.toLowerCase().indexOf(q) !== -1 || a.desktopId.toLowerCase().indexOf(q) !== -1) {
                res.push(a);
            }
        }
        return res;
    }

    function launchDesktopApp(desktopId) {
        executable.exec("nohup gtk-launch \"" + desktopId + "\" >/dev/null 2>&1 &");
        menuRoot.closeRequested();
    }

    function launchShellCmd(cmd) {
        executable.exec("nohup sh -c " + JSON.stringify(cmd) + " >/dev/null 2>&1 &");
        menuRoot.closeRequested();
    }

    function launchFirstResult() {
        if (menuRoot.searchQuery.trim().length > 0 || menuRoot.activeTab === "all") {
            var list = menuRoot.filteredSystemApps();
            if (list.length > 0) {
                launchDesktopApp(list[0].desktopId);
            }
        } else {
            var favs = menuRoot.favoriteCards();
            if (favs.length > 0) {
                launchShellCmd(favs[0].command);
            }
        }
    }

    readonly property string serifFont: Qt.fontFamilies().indexOf("Playfair Display") !== -1
        ? "Playfair Display"
        : (Qt.fontFamilies().indexOf("C059") !== -1 ? "C059" : "Noto Serif")
    readonly property bool showingAllOrSearch: menuRoot.activeTab === "all" || menuRoot.searchQuery.trim().length > 0

    Rectangle {
        anchors.fill: parent
        radius: 26
        color: menuRoot.palCardBg
        border.color: menuRoot.palCardBorder
        border.width: 1

        Behavior on color { ColorAnimation { duration: 300 } }
        Behavior on border.color { ColorAnimation { duration: 300 } }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 26

            // =================================================================
            // COLONNE GAUCHE : "NOTRE ESPACE — Toi & moi" (harmonisée au thème)
            // =================================================================
            Rectangle {
                Layout.preferredWidth: 262
                Layout.fillHeight: true
                radius: 20
                border.color: menuRoot.palCardBorder
                border.width: 1

                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.lighter(menuRoot.palPillBg, 1.25) }
                    GradientStop { position: 0.55; color: menuRoot.palPillBg }
                    GradientStop { position: 1.0; color: menuRoot.palCardBgAlt }
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 24
                    spacing: 12

                    // En-tête : NOTRE ESPACE + Cœur vectoriel fin
                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "NOTRE ESPACE"
                            font.family: "Inter"
                            font.pixelSize: 11
                            font.letterSpacing: 2.2
                            font.weight: Font.Medium
                            color: menuRoot.palTextSecondary
                        }
                        Item { Layout.fillWidth: true }
                        VectorIcon {
                            width: 20
                            height: 20
                            name: "heart"
                            color: menuRoot.palAccent
                            strokeWidth: 1.7
                        }
                    }

                    Item { Layout.fillHeight: true }

                    // Carte Photo Préférée · Illustration officielle Figma + Bouton "Ajouter une photo"
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 16
                        color: menuRoot.palPillHover
                        clip: true

                        Image {
                            id: favPhoto
                            anchors.fill: parent
                            source: menuRoot.favoritePhotoUrl
                            fillMode: Image.PreserveAspectCrop
                            visible: false
                            asynchronous: true
                            layer.enabled: true
                        }

                        Rectangle {
                            id: favRectMask
                            anchors.fill: parent
                            radius: 16
                            color: "#FFFFFF"
                            visible: false
                            layer.enabled: true
                        }

                        MultiEffect {
                            anchors.fill: parent
                            source: favPhoto
                            maskEnabled: true
                            maskSource: favRectMask
                            maskThresholdMin: 0.5
                            maskSpreadAtMin: 1.0
                            visible: favPhoto.status === Image.Ready
                        }

                        // État illustré officiel Figma ("Votre personne préférée, ici." + "Ajouter une photo")
                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 8
                            visible: favPhoto.status !== Image.Ready

                            Image {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                source: Qt.resolvedUrl("../assets/couple-heart-illustration.svg")
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "Votre personne préférée, ici."
                                font.family: "Inter"
                                font.pixelSize: 12
                                color: "#F5E5EE"
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 34
                                radius: 10
                                color: addFavBtn.containsMouse ? menuRoot.palAccentHover : menuRoot.palAccent

                                Text {
                                    anchors.centerIn: parent
                                    text: "Ajouter une photo"
                                    font.family: "Inter"
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                    color: menuRoot.palAccentText
                                }

                                MouseArea {
                                    id: addFavBtn
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: photoPicker.open()
                                }
                            }
                        }

                        // Bouton discret "Changer la photo" en bas quand une photo est déjà choisie
                        Rectangle {
                            visible: favPhoto.status === Image.Ready
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: 10
                            height: 30
                            radius: 9
                            color: changeFavBtn.containsMouse ? "#E63F2D3A" : "#CC2A1F29"

                            Text {
                                anchors.centerIn: parent
                                text: "Changer la photo"
                                font.family: "Inter"
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: "#F9E4EE"
                            }

                            MouseArea {
                                id: changeFavBtn
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: photoPicker.open()
                            }
                        }
                    }

                    // Signature "Toi & moi" + bouton "Modifier le titre" (Figma 7:2)
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        Text {
                            visible: !menuRoot.editingTitle
                            text: Plasmoid.configuration.coupleTitle || "Toi & moi"
                            font.family: menuRoot.serifFont
                            font.pixelSize: 36
                            color: "#FAF5F7"
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            visible: !menuRoot.editingTitle
                            text: Plasmoid.configuration.coupleSubtitle || "Notre petit univers."
                            font.family: "Inter"
                            font.pixelSize: 14
                            color: "#D9C7D0"
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        // Éditeur inline du titre et sous-titre
                        ColumnLayout {
                            visible: menuRoot.editingTitle
                            Layout.fillWidth: true
                            spacing: 6

                            QQC2.TextField {
                                id: titleEditField
                                Layout.fillWidth: true
                                text: Plasmoid.configuration.coupleTitle || "Toi & moi"
                                placeholderText: "Titre (ex: Toi & moi)"
                                color: "#FAF5F7"
                                font.family: "Inter"
                                font.pixelSize: 12
                                background: Rectangle { radius: 8; color: "#2D212B"; border.color: "#7A5B6B"; border.width: 1 }
                            }

                            QQC2.TextField {
                                id: subtitleEditField
                                Layout.fillWidth: true
                                text: Plasmoid.configuration.coupleSubtitle || "Notre petit univers."
                                placeholderText: "Sous-titre"
                                color: "#FAF5F7"
                                font.family: "Inter"
                                font.pixelSize: 11
                                background: Rectangle { radius: 8; color: "#2D212B"; border.color: "#7A5B6B"; border.width: 1 }
                            }
                        }

                        Item { Layout.preferredHeight: 4 }

                        Rectangle {
                            width: menuRoot.editingTitle ? 110 : 136
                            height: 28
                            radius: 9
                            color: editTitleArea.containsMouse ? "#5B4254" : "#493445"

                            Text {
                                anchors.centerIn: parent
                                text: menuRoot.editingTitle ? "Enregistrer" : "Modifier le titre"
                                font.family: "Inter"
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: "#F9E4EE"
                            }

                            MouseArea {
                                id: editTitleArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (menuRoot.editingTitle) {
                                        if (titleEditField.text.trim().length > 0) {
                                            Plasmoid.configuration.coupleTitle = titleEditField.text.trim();
                                        }
                                        if (subtitleEditField.text.trim().length > 0) {
                                            Plasmoid.configuration.coupleSubtitle = subtitleEditField.text.trim();
                                        }
                                        menuRoot.editingTitle = false;
                                    } else {
                                        titleEditField.text = Plasmoid.configuration.coupleTitle || "Toi & moi";
                                        subtitleEditField.text = Plasmoid.configuration.coupleSubtitle || "Notre petit univers.";
                                        menuRoot.editingTitle = true;
                                    }
                                }
                            }
                        }

                        Item { Layout.preferredHeight: 4 }

                        Text {
                            text: "Vos choix, sur cet appareil."
                            font.family: "Inter"
                            font.pixelSize: 11
                            color: "#B4A0AA"
                        }
                    }
                }
            }

            // =================================================================
            // COLONNE DROITE : "Bienvenue chez nous." (Maquettes 01 & 02)
            // =================================================================
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.topMargin: 10
                Layout.bottomMargin: 6
                Layout.rightMargin: 10
                spacing: 15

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

                // Barre de recherche ("Rechercher une application... [Meta]")
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 46
                    radius: 14
                    color: menuRoot.palCardBgAlt
                    border.color: searchInput.activeFocus ? menuRoot.palAccent : menuRoot.palCardBorder
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 12
                        spacing: 12

                        VectorIcon {
                            width: 17
                            height: 17
                            name: "search"
                            color: "#B5A4AE"
                            strokeWidth: 1.8
                        }

                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            color: "#FAF5F7"
                            font.family: "Inter"
                            font.pixelSize: 14
                            clip: true
                            selectByMouse: true
                            onTextChanged: menuRoot.searchQuery = text
                            Keys.onEscapePressed: menuRoot.closeRequested()
                            Keys.onReturnPressed: menuRoot.launchFirstResult()

                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                text: "Rechercher une application..."
                                color: "#8E7F88"
                                font.family: "Inter"
                                font.pixelSize: 14
                                visible: !searchInput.text
                            }
                        }

                        Rectangle {
                            width: 44
                            height: 25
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

                // Onglets : [♡ Favoris]   Toutes les applications   ›
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 14

                    Rectangle {
                        width: 116
                        height: 35
                        radius: 11
                        color: (!menuRoot.showingAllOrSearch) ? menuRoot.palAccent : menuRoot.palCardBgAlt

                        Behavior on color { ColorAnimation { duration: 200 } }

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 8
                            VectorIcon {
                                width: 14
                                height: 14
                                name: "heart"
                                color: (!menuRoot.showingAllOrSearch) ? menuRoot.palAccentText : menuRoot.palAccent
                                strokeWidth: 2.0
                            }
                            Text {
                                text: "Favoris"
                                font.family: "Inter"
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                color: (!menuRoot.showingAllOrSearch) ? menuRoot.palAccentText : "#FAF5F7"
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                searchInput.text = "";
                                menuRoot.searchQuery = "";
                                menuRoot.activeTab = "favorites";
                            }
                        }
                    }

                    Item {
                        width: allAppsText.implicitWidth + 16
                        height: 35

                        Text {
                            id: allAppsText
                            anchors.centerIn: parent
                            text: "Toutes les applications"
                            font.family: "Inter"
                            font.pixelSize: 13
                            font.weight: menuRoot.showingAllOrSearch ? Font.DemiBold : Font.Normal
                            color: menuRoot.showingAllOrSearch ? menuRoot.palAccent : menuRoot.palTextSecondary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: menuRoot.activeTab = "all"
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Item {
                        width: 24
                        height: 24
                        VectorIcon {
                            anchors.centerIn: parent
                            width: 15
                            height: 15
                            name: "chevron-right"
                            color: "#B5A4AE"
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: menuRoot.activeTab = (menuRoot.activeTab === "all" ? "favorites" : "all")
                        }
                    }
                }

                // Zone centrale : Grille 3x2 Favoris (Maquette 01) OU Catalogue complet des vraies apps OS
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 178

                    // Mode Favoris : Grille 3x2 exacte de la Maquette 01
                    GridLayout {
                        anchors.fill: parent
                        visible: !menuRoot.showingAllOrSearch
                        columns: 3
                        columnSpacing: 12
                        rowSpacing: 12

                        Repeater {
                            model: menuRoot.favoriteCards()

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 16
                                color: favAppHover.containsMouse ? menuRoot.palPillHover : menuRoot.palCardBgAlt
                                border.color: favAppHover.containsMouse ? menuRoot.palAccent : menuRoot.palCardBorder
                                border.width: 1

                                Behavior on color { ColorAnimation { duration: 120 } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 16
                                    anchors.rightMargin: 14
                                    spacing: 12

                                    VectorIcon {
                                        width: 22
                                        height: 22
                                        name: modelData.iconName
                                        color: modelData.accentColor
                                        strokeWidth: 1.75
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
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                        Text {
                                            text: modelData.subtitle
                                            font.family: "Inter"
                                            font.pixelSize: 12
                                            color: "#9A8B94"
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }
                                }

                                MouseArea {
                                    id: favAppHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: menuRoot.launchShellCmd(modelData.command)
                                }
                            }
                        }
                    }

                    // Mode "Toutes les applications" ou Recherche : Vraies applications installées sur l'OS
                    GridView {
                        id: allAppsGrid
                        anchors.fill: parent
                        visible: menuRoot.showingAllOrSearch
                        cellWidth: Math.floor(width / 3)
                        cellHeight: 62
                        clip: true
                        model: menuRoot.filteredSystemApps()

                        delegate: Item {
                            width: allAppsGrid.cellWidth
                            height: allAppsGrid.cellHeight

                            Rectangle {
                                anchors.fill: parent
                                anchors.rightMargin: 8
                                anchors.bottomMargin: 8
                                radius: 13
                                color: sysAppHover.containsMouse ? "#2D2632" : "#241F28"
                                border.color: sysAppHover.containsMouse ? "#564552" : "#302935"
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 10
                                    spacing: 10

                                    Kirigami.Icon {
                                        width: 22
                                        height: 22
                                        source: modelData.iconName
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1
                                        Text {
                                            text: modelData.title
                                            font.family: "Inter"
                                            font.pixelSize: 12
                                            font.weight: Font.Medium
                                            color: "#FAF5F7"
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                        Text {
                                            text: modelData.subtitle
                                            font.family: "Inter"
                                            font.pixelSize: 10
                                            color: "#9A8B94"
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }
                                }

                                MouseArea {
                                    id: sysAppHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: menuRoot.launchDesktopApp(modelData.desktopId)
                                }
                            }
                        }
                    }
                }

                // Section "À RETROUVER / Récents" -> "Nos souvenirs · Dossier Images" (texte exact Maquette 01)
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 2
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
                    Layout.preferredHeight: 62
                    radius: 16
                    color: souvenirsHover.containsMouse ? menuRoot.palPillHover : menuRoot.palCardBgAlt
                    border.color: menuRoot.palCardBorder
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
                            color: menuRoot.palPillBg
                            VectorIcon {
                                anchors.centerIn: parent
                                width: 18
                                height: 18
                                name: "image"
                                color: menuRoot.palAccent
                                strokeWidth: 1.7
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
                                text: "Dossier Images"
                                font.family: "Inter"
                                font.pixelSize: 12
                                color: "#9A8B94"
                            }
                        }

                        Item { Layout.fillWidth: true }

                        VectorIcon {
                            width: 15
                            height: 15
                            name: "chevron-right"
                            color: "#B5A4AE"
                        }
                    }

                    MouseArea {
                        id: souvenirsHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            var folder = (Plasmoid.configuration.souvenirsFolder || "~/Images/Nos souvenirs").replace(/^~/, "$HOME");
                            menuRoot.launchShellCmd("mkdir -p \"" + folder + "\" && xdg-open \"" + folder + "\"");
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
                        width: 38
                        height: 38
                        radius: 11
                        color: lockArea.containsMouse ? "#342C3A" : "#27222C"
                        border.color: "#332B38"
                        border.width: 1
                        VectorIcon {
                            anchors.centerIn: parent
                            width: 16
                            height: 16
                            name: "lock"
                            color: "#E8DCE2"
                        }
                        MouseArea {
                            id: lockArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                executable.exec("loginctl lock-session");
                                menuRoot.closeRequested();
                            }
                        }
                    }

                    // Bouton Veille
                    Rectangle {
                        width: 38
                        height: 38
                        radius: 11
                        color: sleepArea.containsMouse ? "#342C3A" : "#27222C"
                        border.color: "#332B38"
                        border.width: 1
                        VectorIcon {
                            anchors.centerIn: parent
                            width: 16
                            height: 16
                            name: "moon"
                            color: "#E8DCE2"
                        }
                        MouseArea {
                            id: sleepArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                executable.exec("systemctl suspend");
                                menuRoot.closeRequested();
                            }
                        }
                    }

                    // Bouton Éteindre (accentué selon le thème)
                    Rectangle {
                        width: 38
                        height: 38
                        radius: 11
                        color: powerArea.containsMouse ? menuRoot.palPillHover : menuRoot.palPillBg
                        border.color: menuRoot.palCardBorder
                        border.width: 1
                        VectorIcon {
                            anchors.centerIn: parent
                            width: 16
                            height: 16
                            name: "power"
                            color: menuRoot.palAccent
                        }
                        MouseArea {
                            id: powerArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                executable.exec("qdbus-qt6 org.kde.LogoutPrompt /LogoutPrompt promptAll || qdbus org.kde.LogoutPrompt /LogoutPrompt promptAll");
                                menuRoot.closeRequested();
                            }
                        }
                    }
                }
            }
        }
    }
}
