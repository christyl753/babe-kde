import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.taskmanager as TaskManager

PlasmoidItem {
    id: morningRoot

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    Layout.minimumWidth: 280
    Layout.minimumHeight: 220
    Layout.preferredWidth: 560
    Layout.preferredHeight: 350

    TaskManager.VirtualDesktopInfo {
        id: virtualDesktopInfo
    }

    readonly property bool onPrimarySpace: !Plasmoid.configuration.onlyOnFirstDesktop
        || !virtualDesktopInfo.desktopIds
        || virtualDesktopInfo.desktopIds.length <= 1
        || virtualDesktopInfo.currentDesktop === virtualDesktopInfo.desktopIds[0]

    readonly property real uiScale: Math.max(0.62, Math.min(1.12, Math.min(width / 560.0, height / 340.0)))
    readonly property string serifFont: Qt.fontFamilies().indexOf("Playfair Display") !== -1
        ? "Playfair Display"
        : (Qt.fontFamilies().indexOf("C059") !== -1 ? "C059" : "Noto Serif")

    // État initial reproduisant exactement la Maquette 03
    property string currentMessageBody: "Coucou mon amour,\nJ'espère que tu as bien dormi.\nUn petit mot pour te rappeler que je t’aime.\nPasse une belle journée."
    property string currentMessageBadge: "Exemple · 07:30"
    property string currentMessageSender: "Un message d'elle, rien que pour toi."
    property var messageHistory: [
        {
            id: "default-1",
            body: "Coucou mon amour,\nJ'espère que tu as bien dormi.\nUn petit mot pour te rappeler que je t’aime.\nPasse une belle journée.",
            timeBadge: "Exemple · 07:30",
            dateLabel: "Vendredi 27 novembre",
            senderNote: "Un message d'elle, rien que pour toi."
        }
    ]

    property string pairingCode: "TOI-MOI-2711"
    property string companionAppUrl: "http://localhost:8765/?pair=TOI-MOI-2711"
    property string pairingMode: "lan"
    property string tunnelStatus: "stopped"
    property string customPublicUrl: ""
    property string hostedCompanionBaseUrl: ""
    property string supabaseUrl: ""
    // Une fois relié (vrai message reçu ou mode distant activé), le bandeau de liaison s'efface discrètement
    readonly property bool isDeviceLinked: (messageHistory && messageHistory.length > 1)
        || (currentMessageBadge.indexOf("Exemple") === -1)
        || (pairingMode !== "lan" && pairingMode.length > 0)

    // Palette dynamique mise à jour en temps réel depuis les photos du fond d'écran
    property color palCardBg: "#221D26"
    property color palCardBorder: "#433642"
    property color palPillBg: "#3F3242"
    property color palPillHover: "#4D3B50"
    property color palAccent: "#F2B8CC"
    property color palAccentHover: "#F8C8D9"
    property color palAccentText: "#231A22"
    property color palTextSecondary: "#A898A1"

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
                        if (parsed.cardBg) morningRoot.palCardBg = parsed.cardBg;
                        if (parsed.cardBorder) morningRoot.palCardBorder = parsed.cardBorder;
                        if (parsed.pillBg) morningRoot.palPillBg = parsed.pillBg;
                        if (parsed.pillHover) morningRoot.palPillHover = parsed.pillHover;
                        if (parsed.accent) morningRoot.palAccent = parsed.accent;
                        if (parsed.accentHover) morningRoot.palAccentHover = parsed.accentHover;
                        if (parsed.accentText) morningRoot.palAccentText = parsed.accentText;
                        if (parsed.textSecondary) morningRoot.palTextSecondary = parsed.textSecondary;
                    } else {
                        if (parsed.latestMessage && parsed.latestMessage.body) {
                            morningRoot.currentMessageBody = parsed.latestMessage.body;
                            morningRoot.currentMessageBadge = parsed.latestMessage.timeBadge || "Exemple · 07:30";
                            if (parsed.latestMessage.senderNote) {
                                morningRoot.currentMessageSender = parsed.latestMessage.senderNote;
                            }
                        }
                        if (parsed.messages && parsed.messages.length > 0) {
                            morningRoot.messageHistory = parsed.messages;
                        }
                        if (parsed.pairing) {
                            morningRoot.pairingCode = parsed.pairing.code || morningRoot.pairingCode;
                            morningRoot.companionAppUrl = parsed.pairing.companionUrl || morningRoot.companionAppUrl;
                            morningRoot.pairingMode = parsed.pairing.mode || "lan";
                            morningRoot.tunnelStatus = parsed.pairing.tunnelStatus || "stopped";
                            morningRoot.customPublicUrl = parsed.pairing.customPublicUrl || "";
                            morningRoot.hostedCompanionBaseUrl = parsed.pairing.hostedCompanionBaseUrl || "";
                            morningRoot.supabaseUrl = parsed.pairing.supabaseUrl || "";
                        }
                    }
                } catch (e) {}
            }
            disconnectSource(source);
        }
    }

    function loadMorningState() {
        stateReader.connectSource("cat \"${XDG_DATA_HOME:-$HOME/.local/share}/babe-kde/state.json\" 2>/dev/null # BABE_STATE");
        stateReader.connectSource("cat \"${XDG_DATA_HOME:-$HOME/.local/share}/babe-kde/theme-palette.json\" 2>/dev/null # BABE_PALETTE");
    }

    Timer {
        interval: 4000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: morningRoot.loadMorningState()
    }

    MessageHistoryDialog {
        id: historyDialog
        messages: morningRoot.messageHistory
        onSelectMessage: function(msg) {
            morningRoot.currentMessageBody = msg.body;
            morningRoot.currentMessageBadge = msg.timeBadge;
            if (msg.senderNote) {
                morningRoot.currentMessageSender = msg.senderNote;
            }
        }
    }

    PairingQRDialog {
        id: pairingDialog
        pairingCode: morningRoot.pairingCode
        companionUrl: morningRoot.companionAppUrl
        currentMode: morningRoot.pairingMode
        tunnelStatus: morningRoot.tunnelStatus
        customPublicUrl: morningRoot.customPublicUrl
        hostedCompanionBaseUrl: morningRoot.hostedCompanionBaseUrl
        supabaseUrl: morningRoot.supabaseUrl
        palCardBg: morningRoot.palCardBg
        palCardBorder: morningRoot.palCardBorder
        palPillBg: morningRoot.palPillBg
        palPillHover: morningRoot.palPillHover
        palAccent: morningRoot.palAccent
        palAccentHover: morningRoot.palAccentHover
        palAccentText: morningRoot.palAccentText
        palTextSecondary: morningRoot.palTextSecondary
        onConfigUpdated: morningRoot.loadMorningState()
    }

    fullRepresentation: Item {
        anchors.fill: parent
        visible: morningRoot.onPrimarySpace
        opacity: morningRoot.onPrimarySpace ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation { duration: 180 }
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: Math.round(20 * morningRoot.uiScale)

            // =================================================================
            // CARTE 1 : "Le mot de ce matin" (Maquette 03 - Haut)
            // =================================================================
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Math.round(26 * morningRoot.uiScale)
                color: morningRoot.palCardBg
                border.color: morningRoot.palCardBorder
                border.width: 1
                clip: true

                Behavior on color { ColorAnimation { duration: 350 } }
                Behavior on border.color { ColorAnimation { duration: 350 } }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Math.round(30 * morningRoot.uiScale)
                    spacing: Math.round(12 * morningRoot.uiScale)

                    // Ligne 1 : Badge Cœur + "TOI & MOI" --- Pilule horaire
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(14 * morningRoot.uiScale)

                        Rectangle {
                            width: Math.max(24, Math.round(34 * morningRoot.uiScale))
                            height: width
                            radius: Math.round(10 * morningRoot.uiScale)
                            color: morningRoot.palAccent

                            Behavior on color { ColorAnimation { duration: 350 } }

                            VectorIcon {
                                anchors.centerIn: parent
                                width: Math.round(parent.width * 0.5)
                                height: width
                                name: "heart"
                                color: morningRoot.palAccentText
                                strokeWidth: 2.0
                            }
                        }

                        Text {
                            text: "TOI & MOI"
                            font.family: "Inter"
                            font.pixelSize: Math.max(9, Math.round(11 * morningRoot.uiScale))
                            font.letterSpacing: 2.0
                            font.weight: Font.Medium
                            color: morningRoot.palTextSecondary
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            height: Math.max(22, Math.round(30 * morningRoot.uiScale))
                            width: Math.max(Math.round(124 * morningRoot.uiScale), timePillText.implicitWidth + Math.round(26 * morningRoot.uiScale))
                            radius: height / 2
                            color: morningRoot.palPillBg

                            Behavior on color { ColorAnimation { duration: 350 } }

                            Text {
                                id: timePillText
                                anchors.centerIn: parent
                                text: morningRoot.currentMessageBadge
                                font.family: "Inter"
                                font.pixelSize: Math.max(10, Math.round(12 * morningRoot.uiScale))
                                color: "#F2E6EC"
                            }
                        }
                    }

                    // Titre "Le mot de ce matin" & Sous-titre
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: Math.round(4 * morningRoot.uiScale)
                        spacing: Math.round(4 * morningRoot.uiScale)

                        Text {
                            text: Plasmoid.configuration.cardTitle || "Le mot de ce matin"
                            font.family: morningRoot.serifFont
                            font.pixelSize: Math.max(19, Math.round(34 * morningRoot.uiScale))
                            color: "#FAF5F7"
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            text: morningRoot.currentMessageSender || Plasmoid.configuration.partnerLabel
                            font.family: "Inter"
                            font.pixelSize: Math.max(10, Math.round(13 * morningRoot.uiScale))
                            color: "#A898A1"
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    // Corps du message entre guillemets français « ... » en Serif éditorial (sans aucun chevauchement)
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: "« " + morningRoot.currentMessageBody + " »"
                            font.family: morningRoot.serifFont
                            font.pixelSize: Math.max(13, Math.round(23 * morningRoot.uiScale))
                            lineHeight: 1.38
                            color: "#F7F1F4"
                            wrapMode: Text.WordWrap
                            elide: Text.ElideRight
                        }
                    }

                    // Ligne de séparation fine
                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: morningRoot.palCardBorder
                        opacity: 0.7
                    }

                    // Pied de carte : "À garder près de soi." | [♡ Appareil relié] | "Tous les messages"
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(14 * morningRoot.uiScale)

                        Text {
                            text: "À garder près de soi."
                            font.family: "Inter"
                            font.pixelSize: Math.max(10, Math.round(12 * morningRoot.uiScale))
                            color: morningRoot.palTextSecondary
                        }

                        Item { Layout.fillWidth: true }

                        // Accès discret pour rouvrir la fenêtre de liaison une fois le bandeau masqué
                        Rectangle {
                            visible: morningRoot.isDeviceLinked
                            height: Math.max(22, Math.round(24 * morningRoot.uiScale))
                            width: linkedLbl.implicitWidth + 16
                            radius: height / 2
                            color: linkedPillHover.containsMouse ? morningRoot.palPillHover : morningRoot.palPillBg
                            border.color: morningRoot.palCardBorder
                            border.width: 1

                            Behavior on color { ColorAnimation { duration: 250 } }

                            Text {
                                id: linkedLbl
                                anchors.centerIn: parent
                                text: "♡ Liaison"
                                font.family: "Inter"
                                font.pixelSize: Math.max(9, Math.round(11 * morningRoot.uiScale))
                                color: morningRoot.palAccent
                            }

                            MouseArea {
                                id: linkedPillHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: pairingDialog.open()
                            }
                        }

                        Text {
                            text: "Tous les messages"
                            font.family: "Inter"
                            font.pixelSize: Math.max(10, Math.round(13 * morningRoot.uiScale))
                            font.weight: Font.Medium
                            color: historyHover.containsMouse ? morningRoot.palAccent : "#EAE0E5"

                            MouseArea {
                                id: historyHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: historyDialog.open()
                            }
                        }
                    }
                }
            }

            // =================================================================
            // CARTE 2 : "Un rendez-vous chaque matin" (s'efface automatiquement après la liaison)
            // =================================================================
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.max(76, Math.round(118 * morningRoot.uiScale))
                visible: Plasmoid.configuration.showPairingCard && !morningRoot.isDeviceLinked
                radius: Math.round(24 * morningRoot.uiScale)
                color: morningRoot.palCardBg
                border.color: morningRoot.palCardBorder
                border.width: 1

                Behavior on color { ColorAnimation { duration: 350 } }
                Behavior on border.color { ColorAnimation { duration: 350 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(30 * morningRoot.uiScale)
                    anchors.rightMargin: Math.round(30 * morningRoot.uiScale)
                    spacing: Math.round(18 * morningRoot.uiScale)

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(4 * morningRoot.uiScale)

                        Text {
                            text: "Un rendez-vous chaque matin"
                            font.family: "Inter"
                            font.pixelSize: Math.max(12, Math.round(17 * morningRoot.uiScale))
                            font.weight: Font.DemiBold
                            color: "#FAF5F7"
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            text: "Elle t'écrit depuis son téléphone.\nSon message apparaît sur ton bureau."
                            font.family: "Inter"
                            font.pixelSize: Math.max(10, Math.round(13 * morningRoot.uiScale))
                            lineHeight: 1.32
                            color: morningRoot.palTextSecondary
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    // Bouton accentué "Relier nos appareils"
                    Rectangle {
                        Layout.preferredWidth: Math.max(132, Math.round(186 * morningRoot.uiScale))
                        Layout.preferredHeight: Math.max(34, Math.round(46 * morningRoot.uiScale))
                        radius: Math.round(13 * morningRoot.uiScale)
                        color: pairHover.containsMouse ? morningRoot.palAccentHover : morningRoot.palAccent

                        Behavior on color { ColorAnimation { duration: 200 } }

                        Text {
                            anchors.centerIn: parent
                            text: "Relier nos appareils"
                            font.family: "Inter"
                            font.pixelSize: Math.max(10, Math.round(13 * morningRoot.uiScale))
                            font.weight: Font.DemiBold
                            color: morningRoot.palAccentText
                        }

                        MouseArea {
                            id: pairHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: pairingDialog.open()
                        }
                    }
                }
            }
        }
    }
}
