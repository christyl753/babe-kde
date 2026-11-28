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
        color: "#1B171E"
        border.color: "#57434F"
        border.width: 1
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
                color: qrPopup.showHelp ? "#F2B8CC" : "#2B232E"
                border.color: qrPopup.showHelp ? "#F2B8CC" : "#443647"
                border.width: 1
                Text {
                    id: helpBtnLabel
                    anchors.centerIn: parent
                    text: qrPopup.showHelp ? "← Retour" : "? Aide"
                    font.family: "Inter"
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: qrPopup.showHelp ? "#231A22" : "#E6D8E0"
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
                color: "#2B232E"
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
        // SECTION AIDE : Guide pas-à-pas pour configurer chaque mode
        // =====================================================================
        Rectangle {
            visible: qrPopup.showHelp
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 16
            color: "#231D28"
            border.color: "#3C3042"
            border.width: 1

            QQC2.ScrollView {
                anchors.fill: parent
                anchors.margins: 18
                clip: true

                ColumnLayout {
                    width: parent.width - 12
                    spacing: 14

                    Text {
                        text: "Guide rapide : comment relier vos appareils ?"
                        font.family: qrPopup.serifFont
                        font.pixelSize: 20
                        color: "#FAF5F7"
                    }

                    Text {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        font.family: "Inter"
                        font.pixelSize: 12
                        lineHeight: 1.45
                        color: "#D9C8D1"
                        text: "1. Wi-Fi Local (le plus simple, 0 config)\n"
                            + "• Connecte ton PC et son téléphone sur la même box Wi-Fi.\n"
                            + "• Clique sur « Wi-Fi Local », puis scanne directement le QR code avec l'appareil photo du téléphone.\n\n"
                            + "2. Tunnel HTTPS (à distance en 4G/5G, en 1 clic)\n"
                            + "• Pour recevoir ses mots depuis une autre ville quand ton PC est allumé.\n"
                            + "• Si besoin, installe cloudflared (sudo dnf install cloudflared) ou laisse le bouton le lancer automatiquement.\n"
                            + "• Clique sur « Activer le Tunnel & Générer QR » puis envoie-lui le lien copié.\n\n"
                            + "3. Cloud Supabase (24h/24, même PC éteint)\n"
                            + "• Crée un projet gratuit sur supabase.com et exécute le fichier supabase/schema.sql dans SQL Editor.\n"
                            + "• Colle l'URL du projet (https://xxx.supabase.co) et la clé publique anon dans l'onglet « Cloud Supabase ».\n"
                            + "• Ses messages arriveront automatiquement dès que tu allumes ton PC.\n\n"
                            + "4. URL / Tailscale (réseau privé VPN)\n"
                            + "• Si vous utilisez Tailscale, entre simplement http://<IP-Tailscale-PC>:8765.\n\n"
                            + "Sécurité : le Code secret couple est exigé pour lire ou envoyer des messages et photos. Tu peux le régénérer à tout moment via « Nouveau code »."
                    }

                    Rectangle {
                        Layout.preferredWidth: 200
                        Layout.preferredHeight: 36
                        radius: 10
                        color: "#F2B8CC"
                        Text {
                            anchors.centerIn: parent
                            text: "J'ai compris, configurer"
                            font.family: "Inter"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: "#231A22"
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: qrPopup.showHelp = false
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
                    color: qrPopup.currentMode === modelData.key ? "#F2B8CC" : "#26202B"
                    border.color: qrPopup.currentMode === modelData.key ? "#F2B8CC" : "#3E3242"
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: modelData.label
                        font.family: "Inter"
                        font.pixelSize: 11
                        font.weight: qrPopup.currentMode === modelData.key ? Font.DemiBold : Font.Normal
                        color: qrPopup.currentMode === modelData.key ? "#231A22" : "#E6D8E0"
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
            color: "#231D27"
            border.color: "#3B3140"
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
                        color: "#F2B8CC"
                        Text {
                            anchors.centerIn: parent
                            text: qrPopup.isBusy ? "Démarrage du tunnel..." : "Activer le Tunnel & Générer QR"
                            font.family: "Inter"
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: "#231A22"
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
                        color: "#F2B8CC"
                        Text {
                            anchors.centerIn: parent
                            text: "Enregistrer & QR"
                            font.family: "Inter"
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: "#231A22"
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
                        color: "#F2B8CC"
                        Text {
                            anchors.centerIn: parent
                            text: "Générer le QR Code"
                            font.family: "Inter"
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: "#231A22"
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
                border.color: "#F2B8CC"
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
                    color: "#26202B"
                    border.color: "#3B3140"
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
                                color: "#A898A1"
                            }
                            Text {
                                text: qrPopup.pairingCode
                                font.family: "Inter"
                                font.pixelSize: 13
                                font.weight: Font.Bold
                                color: "#F2B8CC"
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
                    color: copyHover.containsMouse ? "#382D3D" : "#2D2432"
                    border.color: "#52414E"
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
                    color: "#F2B8CC"
                    wrapMode: Text.WordWrap
                }
            }
        }
    }
}
