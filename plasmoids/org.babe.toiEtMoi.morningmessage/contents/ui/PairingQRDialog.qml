import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2

QQC2.Popup {
    id: qrPopup
    modal: true
    focus: true
    width: 480
    height: 460
    anchors.centerIn: QQC2.Overlay.overlay
    padding: 0

    property string pairingCode: "TOI-MOI-2711"
    property string companionUrl: "http://localhost:5173/?pair=TOI-MOI-2711"
    property string qrImagePath: ""
    property bool isPaired: false

    background: Rectangle {
        radius: 24
        color: "#1B171E"
        border.color: "#57434F"
        border.width: 1
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 28
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: "Relier nos appareils"
                font.family: "Playfair Display"
                font.pixelSize: 25
                color: "#FAF5F7"
            }
            Item { Layout.fillWidth: true }
            Rectangle {
                width: 34
                height: 34
                radius: 10
                color: "#2B232E"
                Text {
                    anchors.centerIn: parent
                    text: "✕"
                    font.pixelSize: 13
                    color: "#FAF5F7"
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: qrPopup.close()
                }
            }
        }

        Text {
            Layout.fillWidth: true
            text: "Scanne ce QR code avec son téléphone ou ouvre le lien ci-dessous pour lui permettre d'envoyer le mot du matin et vos photos souvenirs."
            font.family: "Inter"
            font.pixelSize: 13
            color: "#B5A4AE"
            wrapMode: Text.WordWrap
        }

        // Zone QR Code ou Code Secret de Couple
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 190
            Layout.preferredHeight: 190
            radius: 20
            color: "#FAF5F7"
            border.color: "#F2B8CC"
            border.width: 3

            Image {
                id: qrImg
                anchors.fill: parent
                anchors.margins: 12
                source: qrPopup.qrImagePath ? ("file://" + qrPopup.qrImagePath) : ""
                fillMode: Image.PreserveAspectFit
                visible: status === Image.Ready
            }

            ColumnLayout {
                anchors.centerIn: parent
                visible: qrImg.status !== Image.Ready
                spacing: 8

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "♡"
                    font.pixelSize: 34
                    color: "#4D3844"
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "CODE COUPLE"
                    font.family: "Inter"
                    font.pixelSize: 10
                    font.letterSpacing: 1.8
                    color: "#6E5563"
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: qrPopup.pairingCode
                    font.family: "Inter"
                    font.pixelSize: 18
                    font.weight: Font.Bold
                    color: "#221A23"
                }
            }
        }

        // Badge du code secret et URL directe
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 68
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
                        text: "Code d'appairage :"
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
    }
}
