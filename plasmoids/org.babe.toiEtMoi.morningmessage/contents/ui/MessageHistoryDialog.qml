import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2

QQC2.Popup {
    id: historyPopup
    modal: true
    focus: true
    width: 560
    height: 440
    anchors.centerIn: QQC2.Overlay.overlay
    padding: 0

    property var messages: []
    readonly property string serifFont: Qt.fontFamilies().indexOf("Playfair Display") !== -1
        ? "Playfair Display"
        : (Qt.fontFamilies().indexOf("C059") !== -1 ? "C059" : "Noto Serif")
    signal selectMessage(var msg)

    background: Rectangle {
        radius: 24
        color: "#1B171E"
        border.color: "#4F3D48"
        border.width: 1
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 24
        spacing: 16

        RowLayout {
            Layout.fillWidth: true

            ColumnLayout {
                spacing: 2
                Text {
                    text: "Tous les messages du matin"
                    font.family: historyPopup.serifFont
                    font.pixelSize: 24
                    color: "#FAF5F7"
                }
                Text {
                    text: "Ton carnet de mots doux à relire quand tu veux."
                    font.family: "Inter"
                    font.pixelSize: 12
                    color: "#A898A1"
                }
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
                    onClicked: historyPopup.close()
                }
            }
        }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 12
            clip: true
            model: historyPopup.messages

            delegate: Rectangle {
                width: ListView.view.width
                height: msgColumn.implicitHeight + 28
                radius: 16
                color: itemHover.containsMouse ? "#2B242F" : "#241E28"
                border.color: "#3A2F3D"
                border.width: 1

                ColumnLayout {
                    id: msgColumn
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 14
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        VectorIcon {
                            width: 12
                            height: 12
                            name: "heart"
                            color: "#F2B8CC"
                        }
                        Text {
                            text: modelData.dateLabel || "Ce matin"
                            font.family: "Inter"
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: "#F2B8CC"
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: modelData.timeBadge || "07:30"
                            font.family: "Inter"
                            font.pixelSize: 11
                            color: "#A898A1"
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "« " + modelData.body + " »"
                        font.family: historyPopup.serifFont
                        font.pixelSize: 16
                        color: "#FAF5F7"
                        wrapMode: Text.WordWrap
                    }
                }

                MouseArea {
                    id: itemHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        historyPopup.selectMessage(modelData);
                        historyPopup.close();
                    }
                }
            }
        }
    }
}
