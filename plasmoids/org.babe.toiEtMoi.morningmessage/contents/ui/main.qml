import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: morningRoot

    Plasmoid.backgroundHints: "NoBackground"
    preferredRepresentation: fullRepresentation

    Layout.minimumWidth: 520
    Layout.minimumHeight: 460
    Layout.preferredWidth: 680
    Layout.preferredHeight: 540

    property string stateFilePath: StandardPaths.writableLocation(StandardPaths.GenericDataLocation) + "/babe-kde/state.json"

    // État par défaut reproduisant exactement la Maquette 03
    property string currentMessageBody: "Coucou mon amour,\nJ'espère que tu as bien dormi.\nUn petit mot pour te rappeler que je t’aime.\nPasse une belle journée."
    property string currentMessageBadge: "Exemple · 07:30"
    property string currentMessageSender: "Un message d'elle, rien que pour toi."
    property var messageHistory: [
        {
            id: "default-1",
            body: "Coucou mon amour,\nJ'espère que tu as bien dormi.\nUn petit mot pour te rappeler que je t’aime.\nPasse une belle journée.",
            timeBadge: "Exemple · 07:30",
            dateLabel: "Vendredi 27 novembre",
            senderNote: "Un message d'elle, rien que pour toi.",
            isFavorite: true
        }
    ]

    property string pairingCode: "TOI-MOI-2711"
    property string companionAppUrl: "http://localhost:5173/?pair=TOI-MOI-2711"
    property string qrCodeImagePath: ""
    property bool isPaired: false
    property string partnerName: "Mon amour"

    function loadMorningState() {
        var xhr = new XMLHttpRequest();
        xhr.open("GET", "file://" + stateFilePath, true);
        xhr.onreadystatechange = function() {
            if (xhr.readyState === XMLHttpRequest.DONE && (xhr.status === 200 || xhr.status === 0)) {
                try {
                    if (xhr.responseText && xhr.responseText.length > 0) {
                        var data = JSON.parse(xhr.responseText);
                        if (data.latestMessage) {
                            morningRoot.currentMessageBody = data.latestMessage.body || morningRoot.currentMessageBody;
                            morningRoot.currentMessageBadge = data.latestMessage.timeBadge || "Aujourd'hui · 07:30";
                            if (data.latestMessage.senderNote) {
                                morningRoot.currentMessageSender = data.latestMessage.senderNote;
                            }
                        }
                        if (data.messages && data.messages.length > 0) {
                            morningRoot.messageHistory = data.messages;
                        }
                        if (data.pairing) {
                            morningRoot.pairingCode = data.pairing.code || morningRoot.pairingCode;
                            morningRoot.companionAppUrl = data.pairing.companionUrl || morningRoot.companionAppUrl;
                            morningRoot.qrCodeImagePath = data.pairing.qrImagePath || "";
                            morningRoot.isPaired = Boolean(data.pairing.isPaired);
                            morningRoot.partnerName = data.pairing.partnerName || morningRoot.partnerName;
                        }
                    }
                } catch (e) {
                    console.warn("ToiEtMoi MorningMessage: erreur lecture state.json", e);
                }
            }
        };
        xhr.send();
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
        }
    }

    PairingQRDialog {
        id: pairingDialog
        pairingCode: morningRoot.pairingCode
        companionUrl: morningRoot.companionAppUrl
        qrImagePath: morningRoot.qrCodeImagePath
        isPaired: morningRoot.isPaired
    }

    fullRepresentation: Item {
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            spacing: 20

            // =================================================================
            // CARTE 1 : "Le mot de ce matin" (Maquette 03 - Haut)
            // =================================================================
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 26
                color: "#221D26"
                border.color: "#433642"
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 32
                    spacing: 16

                    // Ligne 1 : Badge Cœur Rose + "TOI & MOI" --- Pilule "Exemple · 07:30"
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 14

                        Rectangle {
                            width: 34
                            height: 34
                            radius: 10
                            color: "#F2B8CC"

                            Text {
                                anchors.centerIn: parent
                                text: "♡"
                                font.pixelSize: 17
                                font.bold: true
                                color: "#231A22"
                            }
                        }

                        Text {
                            text: "TOI & MOI"
                            font.family: "Inter"
                            font.pixelSize: 11
                            font.letterSpacing: 2.0
                            font.weight: Font.Medium
                            color: "#D9C8D1"
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            height: 30
                            width: Math.max(135, timePillText.implicitWidth + 28)
                            radius: 15
                            color: "#3F3242"

                            Text {
                                id: timePillText
                                anchors.centerIn: parent
                                text: morningRoot.currentMessageBadge
                                font.family: "Inter"
                                font.pixelSize: 12
                                color: "#DECED7"
                            }
                        }
                    }

                    Item { Layout.preferredHeight: 4 }

                    // Titre "Le mot de ce matin" & Sous-titre
                    ColumnLayout {
                        spacing: 6
                        Text {
                            text: Plasmoid.configuration.cardTitle || "Le mot de ce matin"
                            font.family: "Playfair Display"
                            font.pixelSize: 32
                            color: "#FAF5F7"
                        }
                        Text {
                            text: morningRoot.currentMessageSender || Plasmoid.configuration.partnerLabel
                            font.family: "Inter"
                            font.pixelSize: 13
                            color: "#A898A1"
                        }
                    }

                    Item { Layout.preferredHeight: 6 }

                    // Corps du message entre guillemets français « ... » en Serif
                    Text {
                        id: quoteText
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        verticalAlignment: Text.AlignVCenter
                        text: "« " + morningRoot.currentMessageBody + " »"
                        font.family: "Playfair Display"
                        font.pixelSize: 22
                        lineHeight: 1.42
                        color: "#F7F1F4"
                        wrapMode: Text.WordWrap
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
                            font.pixelSize: 12
                            color: "#9E8F98"
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: "Tous les messages"
                            font.family: "Inter"
                            font.pixelSize: 13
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
                Layout.preferredHeight: 120
                visible: Plasmoid.configuration.showPairingCard
                radius: 24
                color: "#221D26"
                border.color: "#433642"
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 32
                    anchors.rightMargin: 32
                    spacing: 20

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            text: morningRoot.isPaired
                                  ? ("Appareil relié avec " + morningRoot.partnerName + " ♡")
                                  : "Un rendez-vous chaque matin"
                            font.family: "Inter"
                            font.pixelSize: 17
                            font.weight: Font.DemiBold
                            color: "#FAF5F7"
                        }

                        Text {
                            text: "Elle t'écrit depuis son téléphone.\nSon message apparaît sur ton bureau."
                            font.family: "Inter"
                            font.pixelSize: 13
                            lineHeight: 1.35
                            color: "#A898A1"
                        }
                    }

                    // Bouton Rose Poudré "Relier nos appareils"
                    Rectangle {
                        Layout.preferredWidth: 185
                        Layout.preferredHeight: 46
                        radius: 13
                        color: pairHover.containsMouse ? "#F8C8D9" : "#F2B8CC"

                        Behavior on color { ColorAnimation { duration: 130 } }

                        Text {
                            anchors.centerIn: parent
                            text: "Relier nos appareils"
                            font.family: "Inter"
                            font.pixelSize: 13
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
