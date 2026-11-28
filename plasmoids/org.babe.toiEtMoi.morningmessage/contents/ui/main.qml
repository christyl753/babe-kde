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

    Layout.minimumWidth: 340
    Layout.minimumHeight: 280
    Layout.preferredWidth: 740
    Layout.preferredHeight: 540

    TaskManager.VirtualDesktopInfo {
        id: virtualDesktopInfo
    }

    readonly property bool onPrimarySpace: !Plasmoid.configuration.onlyOnFirstDesktop
        || !virtualDesktopInfo.desktopIds
        || virtualDesktopInfo.desktopIds.length <= 1
        || virtualDesktopInfo.currentDesktop === virtualDesktopInfo.desktopIds[0]

    readonly property real uiScale: Math.max(0.56, Math.min(1.22, Math.min(width / 720.0, height / 520.0)))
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

    P5Support.DataSource {
        id: stateReader
        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) {
            var raw = (data["stdout"] || "").trim();
            if (raw.length > 0) {
                try {
                    var parsed = JSON.parse(raw);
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
                } catch (e) {}
            }
            disconnectSource(source);
        }
    }

    function loadMorningState() {
        stateReader.connectSource("cat \"${XDG_DATA_HOME:-$HOME/.local/share}/babe-kde/state.json\" 2>/dev/null");
    }

    Timer {
        interval: 3500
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
                color: "#221D26"
                border.color: "#433642"
                border.width: 1
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Math.round(30 * morningRoot.uiScale)
                    spacing: Math.round(12 * morningRoot.uiScale)

                    // Ligne 1 : Badge Cœur Rose + "TOI & MOI" --- Pilule "Exemple · 07:30"
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(14 * morningRoot.uiScale)

                        Rectangle {
                            width: Math.max(24, Math.round(34 * morningRoot.uiScale))
                            height: width
                            radius: Math.round(10 * morningRoot.uiScale)
                            color: "#F2B8CC"

                            VectorIcon {
                                anchors.centerIn: parent
                                width: Math.round(parent.width * 0.5)
                                height: width
                                name: "heart"
                                color: "#231A22"
                                strokeWidth: 2.0
                            }
                        }

                        Text {
                            text: "TOI & MOI"
                            font.family: "Inter"
                            font.pixelSize: Math.max(9, Math.round(11 * morningRoot.uiScale))
                            font.letterSpacing: 2.0
                            font.weight: Font.Medium
                            color: "#D9C8D1"
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            height: Math.max(22, Math.round(30 * morningRoot.uiScale))
                            width: Math.max(Math.round(124 * morningRoot.uiScale), timePillText.implicitWidth + Math.round(26 * morningRoot.uiScale))
                            radius: height / 2
                            color: "#3F3242"

                            Text {
                                id: timePillText
                                anchors.centerIn: parent
                                text: morningRoot.currentMessageBadge
                                font.family: "Inter"
                                font.pixelSize: Math.max(10, Math.round(12 * morningRoot.uiScale))
                                color: "#DECED7"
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
                        color: "#352C38"
                    }

                    // Pied de carte : "À garder près de soi." | "Tous les messages"
                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            text: "À garder près de soi."
                            font.family: "Inter"
                            font.pixelSize: Math.max(10, Math.round(12 * morningRoot.uiScale))
                            color: "#9E8F98"
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: "Tous les messages"
                            font.family: "Inter"
                            font.pixelSize: Math.max(10, Math.round(13 * morningRoot.uiScale))
                            font.weight: Font.Medium
                            color: historyHover.containsMouse ? "#F2B8CC" : "#EAE0E5"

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
            // CARTE 2 : "Un rendez-vous chaque matin" + "Relier nos appareils"
            // =================================================================
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.max(76, Math.round(118 * morningRoot.uiScale))
                visible: Plasmoid.configuration.showPairingCard
                radius: Math.round(24 * morningRoot.uiScale)
                color: "#221D26"
                border.color: "#433642"
                border.width: 1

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
                            color: "#A898A1"
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    // Bouton Rose Poudré "Relier nos appareils"
                    Rectangle {
                        Layout.preferredWidth: Math.max(132, Math.round(186 * morningRoot.uiScale))
                        Layout.preferredHeight: Math.max(34, Math.round(46 * morningRoot.uiScale))
                        radius: Math.round(13 * morningRoot.uiScale)
                        color: pairHover.containsMouse ? "#F8C8D9" : "#F2B8CC"

                        Behavior on color { ColorAnimation { duration: 130 } }

                        Text {
                            anchors.centerIn: parent
                            text: "Relier nos appareils"
                            font.family: "Inter"
                            font.pixelSize: Math.max(10, Math.round(13 * morningRoot.uiScale))
                            font.weight: Font.DemiBold
                            color: "#231A22"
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
