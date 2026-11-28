import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.prison as Prison
import org.kde.plasma.plasma5support as P5Support

QQC2.Popup {
    id: qrPopup
    modal: true
    focus: true
    width: 720
    height: 640
    anchors.centerIn: QQC2.Overlay.overlay
    padding: 0
    clip: true

    property string pairingCode: "TOI-MOI-2711"
    property string companionUrl: "http://localhost:8765/?pair=TOI-MOI-2711"
    property string currentMode: "lan" // "lan" | "tunnel" | "supabase" | "custom"
    property string tunnelStatus: "stopped"
    property string tunnelError: ""
    property string customPublicUrl: ""
    property string hostedCompanionBaseUrl: ""
    property string supabaseUrl: ""
    property string statusBanner: ""
    property bool isBusy: false
    property bool showHelp: false
    property int helpSlideIndex: 0

    // Palette dynamique transmise en temps réel par morningmessage/main.qml
    property color palCardBg: "#1B171E"
    property color palCardBorder: "#57434F"
    property color palPillBg: "#2B232E"
    property color palPillHover: "#382D3D"
    property color palAccent: "#F2B8CC"
    property color palAccentHover: "#F8C8D9"
    property color palAccentText: "#231A22"
    property color palTextSecondary: "#B5A4AE"
    readonly property var helpSlides: [
        {
            kicker: "ÉTAPE 1 / 3 · CHOISIR LE MODE",
            title: "Relier votre bureau KDE au téléphone",
            image: Qt.resolvedUrl("../assets/guide-01-modes.svg"),
            rows: [
                { badge: "01", title: "Wi-Fi Local (0 config)", desc: "Même box Wi-Fi : cliquez sur Wi-Fi Local et scannez le QR." },
                { badge: "02", title: "Tailscale HTTPS (Recommandé à distance)", desc: "Lancez ./scripts/setup-tailscale-babe.sh pour une URL HTTPS fixe partout en 4G/5G." },
                { badge: "03", title: "Tunnel HTTPS ou Cloud 24h", desc: "Cloudflare en 1 clic (PC allumé) ou Supabase perso (même PC éteint)." }
            ]
        },
        {
            kicker: "ÉTAPE 2 / 3 · QR CODE & SÉCURITÉ",
            title: "Scanner ou envoyer le lien d'invitation",
            image: Qt.resolvedUrl("../assets/guide-02-qr.svg"),
            rows: [
                { badge: "QR", title: "QR Code généré automatiquement", desc: "Contient l'adresse de votre PC et le Code secret couple." },
                { badge: "📋", title: "Bouton Copier le lien", desc: "Envoyez le lien par WhatsApp/SMS si elle n'est pas devant l'écran." },
                { badge: "🔒", title: "Code haute entropie + Anti brute-force", desc: "Régénérable à tout moment via « ↻ Nouveau code »." }
            ]
        },
        {
            kicker: "ÉTAPE 3 / 3 · SUR SON TÉLÉPHONE",
            title: "Installer l'app & personnaliser son icône",
            image: Qt.resolvedUrl("../assets/guide-03-mobile.svg"),
            rows: [
                { badge: "APK", title: "App Android Toi & moi (ou PWA)", desc: "Collez le lien d'invitation dans l'onglet Connexion : tout se remplit seul." },
                { badge: "♡", title: "Icône personnalisée sur l'écran d'accueil", desc: "Choisissez Cœur Rose, Lune Dorée, Étoile Lavande ou Infini Menthe." },
                { badge: "💌", title: "Mots du matin & Photos J2 · Elle", desc: "Ses mots et souvenirs apparaissent en direct sur votre bureau Nobara KDE." }
            ]
        }
    ]

    signal configUpdated()

    readonly property string serifFont: Qt.fontFamilies().indexOf("Playfair Display") !== -1
        ? "Playfair Display"
        : (Qt.fontFamilies().indexOf("C059") !== -1 ? "C059" : "Noto Serif")

    P5Support.DataSource {
        id: remoteApiRunner
        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) {
            qrPopup.isBusy = false;
            var out = (data["stdout"] || "").trim();
            if (out.length > 0) {
                try {
                    var res = JSON.parse(out);
                    if (res.pairing) {
                        qrPopup.pairingCode = res.pairing.code || qrPopup.pairingCode;
                        qrPopup.companionUrl = res.pairing.companionUrl || qrPopup.companionUrl;
                        qrPopup.currentMode = res.pairing.mode || qrPopup.currentMode;
                        qrPopup.tunnelStatus = res.pairing.tunnelStatus || "stopped";
                        qrPopup.tunnelError = res.pairing.tunnelError || "";
                        if (res.pairing.tunnelError && qrPopup.currentMode === "tunnel") {
                            qrPopup.statusBanner = res.pairing.tunnelError;
                        } else {
                            qrPopup.statusBanner = "✓ Moyen de connexion appliqué — QR code mis à jour !";
                        }
                        qrPopup.configUpdated();
                    }
                } catch (e) {
                    qrPopup.statusBanner = "Configuration enregistrée.";
                }
            }
            disconnectSource(source);
        }
    }

    function sendRemoteConfig(payloadObj) {
        qrPopup.isBusy = true;
        qrPopup.statusBanner = "Application de la configuration et génération du QR Code...";
        var jsonStr = JSON.stringify(payloadObj).replace(/'/g, "'\\''");
        var cmd = "curl -sS -X POST http://127.0.0.1:8765/api/remote-config -H 'Content-Type: application/json' -d '" + jsonStr + "'";
        remoteApiRunner.connectSource(cmd);
    }

    background: Rectangle {
        radius: 24
        color: qrPopup.palCardBg
        border.color: qrPopup.palCardBorder
        border.width: 1

        Behavior on color { ColorAnimation { duration: 300 } }
        Behavior on border.color { ColorAnimation { duration: 300 } }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 24
        spacing: 12

        // En-tête
        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: "Relier nos appareils (Local & À distance)"
                    font.family: qrPopup.serifFont
                    font.pixelSize: 23
                    color: "#FAF5F7"
                }
                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: "Choisis ton moyen de connexion personnel : le QR code est généré automatiquement."
                    font.family: "Inter"
                    font.pixelSize: 12
                    color: "#B5A4AE"
                }
            }
            Item { Layout.fillWidth: true }
            // Bouton Aide (Guide de configuration)
            Rectangle {
                height: 34
                width: helpBtnLabel.implicitWidth + 20
                radius: 10
                color: qrPopup.showHelp ? qrPopup.palAccent : qrPopup.palPillBg
                border.color: qrPopup.showHelp ? qrPopup.palAccent : qrPopup.palCardBorder
                border.width: 1
                Text {
                    id: helpBtnLabel
                    anchors.centerIn: parent
                    text: qrPopup.showHelp ? "← Retour" : "? Aide"
                    font.family: "Inter"
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: qrPopup.showHelp ? qrPopup.palAccentText : "#E6D8E0"
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: qrPopup.showHelp = !qrPopup.showHelp
                }
            }
            Rectangle {
                width: 34
                height: 34
                radius: 10
                color: qrPopup.palPillBg
                VectorIcon {
                    anchors.centerIn: parent
                    width: 14
                    height: 14
                    name: "close"
                    color: "#FAF5F7"
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: qrPopup.close()
                }
            }
        }

        // =====================================================================
        // SECTION AIDE : Slides illustrés & rangées guidées (Desktop -> Téléphone)
        // =====================================================================
        Rectangle {
            visible: qrPopup.showHelp
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 18
            color: "#231D28"
            border.color: "#3C3042"
            border.width: 1

            readonly property var activeSlide: qrPopup.helpSlides[qrPopup.helpSlideIndex]

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 12

                // En-tête du slide + indicateurs de progression
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        height: 24
                        width: kickerTxt.implicitWidth + 18
                        radius: 12
                        color: "#33273B"
                        Text {
                            id: kickerTxt
                            anchors.centerIn: parent
                            text: parent.parent.parent.parent.activeSlide.kicker
                            font.family: "Inter"
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            font.letterSpacing: 1.1
                            color: "#F2B8CC"
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Row {
                        spacing: 6
                        Repeater {
                            model: qrPopup.helpSlides.length
                            Rectangle {
                                width: qrPopup.helpSlideIndex === index ? 22 : 8
                                height: 8
                                radius: 4
                                color: qrPopup.helpSlideIndex === index ? "#F2B8CC" : "#4A3B52"
                                Behavior on width { NumberAnimation { duration: 160 } }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: qrPopup.helpSlideIndex = index
                                }
                            }
                        }
                    }
                }

                // Titre éditorial du slide
                Text {
                    Layout.fillWidth: true
                    text: parent.parent.activeSlide.title
                    font.family: qrPopup.serifFont
                    font.pixelSize: 21
                    color: "#FAF5F7"
                    elide: Text.ElideRight
                }

                // Visuel illustré du slide (SVG dédié)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 132
                    radius: 16
                    color: "#1B1522"
                    border.color: "#3A2E42"
                    border.width: 1

                    Image {
                        anchors.fill: parent
                        anchors.margins: 8
                        source: parent.parent.parent.activeSlide.image
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }
                }

                // Rangées d'étapes guidées ("rangées")
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 8

                    Repeater {
                        model: parent.parent.parent.activeSlide.rows

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 54
                            radius: 13
                            color: "#1B1621"
                            border.color: "#382C3F"
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 12

                                Rectangle {
                                    width: 34
                                    height: 34
                                    radius: 10
                                    color: "#F2B8CC"
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.badge
                                        font.family: "Inter"
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                        color: "#231A22"
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.title
                                        font.family: "Inter"
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                        color: "#FAF5F7"
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.desc
                                        font.family: "Inter"
                                        font.pixelSize: 11
                                        color: "#BBAAB4"
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }
                }

                // Navigation des slides : Précédent / Suivant / Configurer
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        height: 36
                        width: 112
                        radius: 10
                        color: "#2F2536"
                        opacity: qrPopup.helpSlideIndex > 0 ? 1.0 : 0.45
                        Text {
                            anchors.centerIn: parent
                            text: "← Précédent"
                            font.family: "Inter"
                            font.pixelSize: 12
                            color: "#FAF5F7"
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            enabled: qrPopup.helpSlideIndex > 0
                            onClicked: qrPopup.helpSlideIndex = Math.max(0, qrPopup.helpSlideIndex - 1)
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        height: 36
                        width: 175
                        radius: 10
                        color: "#F2B8CC"
                        Text {
                            anchors.centerIn: parent
                            text: qrPopup.helpSlideIndex < qrPopup.helpSlides.length - 1
                                ? "Étape suivante →"
                                : "Configurer maintenant"
                            font.family: "Inter"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: "#231A22"
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (qrPopup.helpSlideIndex < qrPopup.helpSlides.length - 1) {
                                    qrPopup.helpSlideIndex += 1;
                                } else {
                                    qrPopup.showHelp = false;
                                }
                            }
                        }
                    }
                }
            }
        }

        // Sélecteur des 4 moyens de connexion configurables par l'utilisateur (Zéro frais partagés)
        RowLayout {
            visible: !qrPopup.showHelp
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: [
                    { key: "lan", label: "Wi-Fi Local" },
                    { key: "tunnel", label: "Tunnel HTTPS" },
                    { key: "supabase", label: "Cloud Supabase" },
                    { key: "custom", label: "URL / Tailscale" }
                ]

                Rectangle {
                    Layout.fillWidth: true
                    height: 34
                    radius: 10
                    color: qrPopup.currentMode === modelData.key ? qrPopup.palAccent : qrPopup.palPillBg
                    border.color: qrPopup.currentMode === modelData.key ? qrPopup.palAccent : qrPopup.palCardBorder
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 180 } }

                    Text {
                        anchors.centerIn: parent
                        text: modelData.label
                        font.family: "Inter"
                        font.pixelSize: 11
                        font.weight: qrPopup.currentMode === modelData.key ? Font.DemiBold : Font.Normal
                        color: qrPopup.currentMode === modelData.key ? qrPopup.palAccentText : "#E6D8E0"
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            qrPopup.currentMode = modelData.key;
                            if (modelData.key === "lan") {
                                qrPopup.sendRemoteConfig({ mode: "lan" });
                            }
                        }
                    }
                }
            }
        }

        // Zone de configuration spécifique au mode choisi
        Rectangle {
            visible: !qrPopup.showHelp
            Layout.fillWidth: true
            Layout.preferredHeight: 138
            radius: 16
            color: Qt.lighter(qrPopup.palCardBg, 1.15)
            border.color: qrPopup.palCardBorder
            border.width: 1

            // MODE 1 : WI-FI LOCAL
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                visible: qrPopup.currentMode === "lan"
                spacing: 8

                Text {
                    text: "Mode Wi-Fi Local : idéal quand vous êtes sous le même toit."
                    font.family: "Inter"
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: "#FAF5F7"
                }
                Text {
                    Layout.fillWidth: true
                    text: "Aucune configuration externe requise. Si ta petite amie est à distance dans une autre ville, clique sur l'onglet « Tunnel HTTPS » ou « Cloud 24h/24 » ci-dessus."
                    font.family: "Inter"
                    font.pixelSize: 11
                    color: "#B5A4AE"
                    wrapMode: Text.WordWrap
                }
                Item { Layout.fillHeight: true }
            }

            // MODE 2 : TUNNEL HTTPS GRATUIT À DISTANCE (Cloudflare Quick Tunnel)
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                visible: qrPopup.currentMode === "tunnel"
                spacing: 8

                Text {
                    text: "Tunnel HTTPS public gratuit (Cloudflare Quick Tunnel)"
                    font.family: "Inter"
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: "#FAF5F7"
                }
                Text {
                    Layout.fillWidth: true
                    text: "Crée en 1 clic une adresse https://....trycloudflare.com reliée à ton PC Nobara. Ta petite amie scanne le QR code ou ouvre le lien depuis n'importe où (4G/5G/Wi-Fi distant)."
                    font.family: "Inter"
                    font.pixelSize: 11
                    color: "#B5A4AE"
                    wrapMode: Text.WordWrap
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        height: 34
                        width: 215
                        radius: 10
                        color: qrPopup.palAccent
                        Text {
                            anchors.centerIn: parent
                            text: qrPopup.isBusy ? "Démarrage du tunnel..." : "Activer le Tunnel & Générer QR"
                            font.family: "Inter"
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: qrPopup.palAccentText
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: qrPopup.sendRemoteConfig({ mode: "tunnel", action: "start_tunnel" })
                        }
                    }

                    Rectangle {
                        height: 34
                        width: 110
                        radius: 10
                        color: "#312836"
                        visible: qrPopup.tunnelStatus === "running"
                        Text {
                            anchors.centerIn: parent
                            text: "Arrêter tunnel"
                            font.family: "Inter"
                            font.pixelSize: 11
                            color: "#E5D5DE"
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: qrPopup.sendRemoteConfig({ mode: "lan", action: "stop_tunnel" })
                        }
                    }

                    Item { Layout.fillWidth: true }
                }
            }

            // MODE 3 : INSTANCE CLOUD 24H/24 PERSONNELLE (Supabase BYO - PC même éteint)
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                visible: qrPopup.currentMode === "supabase"
                spacing: 6

                Text {
                    text: "Instance Cloud 24h/24 (Ton propre projet Supabase gratuit — fonctionne même PC éteint)"
                    font.family: "Inter"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: "#FAF5F7"
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        Layout.fillWidth: true
                        height: 30
                        radius: 8
                        color: "#18141C"
                        border.color: "#3E3242"
                        TextInput {
                            id: sbUrlInput
                            anchors.fill: parent
                            anchors.margins: 7
                            color: "#FAF5F7"
                            font.family: "Inter"
                            font.pixelSize: 11
                            clip: true
                            text: qrPopup.supabaseUrl
                            Text {
                                anchors.fill: parent
                                text: "Project URL (https://xxx.supabase.co)"
                                color: "#7D6E77"
                                font.pixelSize: 11
                                visible: !sbUrlInput.text
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 30
                        radius: 8
                        color: "#18141C"
                        border.color: "#3E3242"
                        TextInput {
                            id: sbKeyInput
                            anchors.fill: parent
                            anchors.margins: 7
                            color: "#FAF5F7"
                            font.family: "Inter"
                            font.pixelSize: 11
                            clip: true
                            Text {
                                anchors.fill: parent
                                text: "Anon Public Key (eyJ...)"
                                color: "#7D6E77"
                                font.pixelSize: 11
                                visible: !sbKeyInput.text
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        Layout.fillWidth: true
                        height: 30
                        radius: 8
                        color: "#18141C"
                        border.color: "#3E3242"
                        TextInput {
                            id: hostedAppInput
                            anchors.fill: parent
                            anchors.margins: 7
                            color: "#FAF5F7"
                            font.family: "Inter"
                            font.pixelSize: 11
                            clip: true
                            text: qrPopup.hostedCompanionBaseUrl
                            Text {
                                anchors.fill: parent
                                text: "URL de la PWA hébergée (ex: https://ton-pseudo.github.io/babe-kde)"
                                color: "#7D6E77"
                                font.pixelSize: 11
                                visible: !hostedAppInput.text
                            }
                        }
                    }

                    Rectangle {
                        width: 135
                        height: 30
                        radius: 8
                        color: qrPopup.palAccent
                        Text {
                            anchors.centerIn: parent
                            text: "Enregistrer & QR"
                            font.family: "Inter"
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: qrPopup.palAccentText
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                qrPopup.sendRemoteConfig({
                                    mode: "supabase",
                                    supabaseUrl: sbUrlInput.text,
                                    supabaseAnonKey: sbKeyInput.text,
                                    hostedCompanionBaseUrl: hostedAppInput.text
                                });
                            }
                        }
                    }
                }
            }

            // MODE 4 : URL / TAILSCALE / VPS PERSONNALISÉ
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                visible: qrPopup.currentMode === "custom"
                spacing: 8

                Text {
                    text: "URL distante personnalisée (Tailscale Funnel, Ngrok, VPS ou domaine perso)"
                    font.family: "Inter"
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: "#FAF5F7"
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        Layout.fillWidth: true
                        height: 34
                        radius: 9
                        color: "#18141C"
                        border.color: "#3E3242"
                        TextInput {
                            id: customUrlInput
                            anchors.fill: parent
                            anchors.margins: 8
                            color: "#FAF5F7"
                            font.family: "Inter"
                            font.pixelSize: 12
                            clip: true
                            text: qrPopup.customPublicUrl
                            Text {
                                anchors.fill: parent
                                text: "https://mon-bureau.ts.net ou https://mon-tunnel.ngrok.app"
                                color: "#7D6E77"
                                font.pixelSize: 12
                                visible: !customUrlInput.text
                            }
                        }
                    }

                    Rectangle {
                        width: 145
                        height: 34
                        radius: 9
                        color: qrPopup.palAccent
                        Text {
                            anchors.centerIn: parent
                            text: "Générer le QR Code"
                            font.family: "Inter"
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: qrPopup.palAccentText
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                qrPopup.sendRemoteConfig({
                                    mode: "custom",
                                    customPublicUrl: customUrlInput.text
                                });
                            }
                        }
                    }
                }
            }
        }

        // Vrai QR Code natif KDE Prison mis à jour dynamiquement avec l'URL du mode choisi
        RowLayout {
            visible: !qrPopup.showHelp
            Layout.fillWidth: true
            spacing: 18

            Rectangle {
                Layout.preferredWidth: 186
                Layout.preferredHeight: 186
                radius: 20
                color: "#FAF5F7"
                border.color: qrPopup.palAccent
                border.width: 3

                Prison.Barcode {
                    anchors.fill: parent
                    anchors.margins: 12
                    barcodeType: Prison.Barcode.QRCode
                    content: qrPopup.companionUrl
                    foregroundColor: "#221A23"
                    backgroundColor: "#FAF5F7"
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 82
                    radius: 14
                    color: qrPopup.palPillBg
                    border.color: qrPopup.palCardBorder
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "Code secret couple :"
                                font.family: "Inter"
                                font.pixelSize: 12
                                color: qrPopup.palTextSecondary
                            }
                            Text {
                                text: qrPopup.pairingCode
                                font.family: "Inter"
                                font.pixelSize: 13
                                font.weight: Font.Bold
                                color: qrPopup.palAccent
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: "↻ Nouveau code"
                                font.family: "Inter"
                                font.pixelSize: 11
                                color: "#DECED7"
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: qrPopup.sendRemoteConfig({ action: "regenerate_code" })
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: qrPopup.companionUrl
                            font.family: "Inter"
                            font.pixelSize: 11
                            color: "#D9C8D1"
                            elide: Text.ElideMiddle
                        }
                    }
                }

                // Bouton Copier le lien à envoyer à sa petite amie (WhatsApp / SMS / Instagram)
                Rectangle {
                    Layout.fillWidth: true
                    height: 38
                    radius: 11
                    color: copyHover.containsMouse ? qrPopup.palPillHover : qrPopup.palPillBg
                    border.color: qrPopup.palCardBorder
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "📋 Copier le lien d'invitation à lui envoyer à distance"
                        font.family: "Inter"
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: "#FAF5F7"
                    }

                    MouseArea {
                        id: copyHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            clipHelper.text = qrPopup.companionUrl;
                            clipHelper.selectAll();
                            clipHelper.copy();
                            qrPopup.statusBanner = "✓ Lien copié ! Tu peux lui envoyer par message pour qu'elle t'écrive à distance.";
                        }
                    }
                }

                TextEdit {
                    id: clipHelper
                    visible: false
                }

                Text {
                    Layout.fillWidth: true
                    visible: qrPopup.statusBanner.length > 0
                    text: qrPopup.statusBanner
                    font.family: "Inter"
                    font.pixelSize: 11
                    color: qrPopup.palAccent
                    wrapMode: Text.WordWrap
                }
            }
        }
    }
}
