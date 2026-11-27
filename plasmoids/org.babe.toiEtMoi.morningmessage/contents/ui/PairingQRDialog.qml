import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.prison as Prison

QQC2.Popup {
    id: qrPopup
    modal: true
    focus: true
    width: 460
    height: 440
    anchors.centerIn: QQC2.Overlay.overlay
    padding: 0

    property string pairingCode: "TOI-MOI-2711"
    property string companionUrl: "http://localhost:8765/?pair=TOI-MOI-2711"
    readonly property string serifFont: Qt.fontFamilies().indexOf("Playfair Display") !== -1
        ? "Playfair Display"
        : (Qt.fontFamilies().indexOf("C059") !== -1 ? "C059" : "Noto Serif")

    background: Rectangle {
        radius: 24
        color: "#1B171E"
        border.color: "#57434F"
        border.width: 1
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 26
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: "Relier nos appareils"
                font.family: qrPopup.serifFont
                font.pixelSize: 25
                color: "#FAF5F7"
            }
            Item { Layout.fillWidth: true }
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

        Text {
            Layout.fillWidth: true
            text: "Scanne ce QR code depuis son téléphone (même Wi-Fi ou Tailscale) pour lui permettre d'écrire le mot du matin et d'envoyer vos photos souvenirs."
            font.family: "Inter"
            font.pixelSize: 13
            color: "#B5A4AE"
            wrapMode: Text.WordWrap
        }

        // Vrai QR Code natif KDE Prison généré en direct
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 184
            Layout.preferredHeight: 184
            radius: 20
            color: "#FAF5F7"
            border.color: "#F2B8CC"
            border.width: 3

            Prison.Barcode {
                anchors.fill: parent
                anchors.margins: 14
                barcodeType: Prison.Barcode.QRCode
                content: qrPopup.companionUrl
                foregroundColor: "#221A23"
                backgroundColor: "#FAF5F7"
            }
        }

        // Badge du code couple et URL locale directe
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 64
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
                        text: "Code couple :"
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
