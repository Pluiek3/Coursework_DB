import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Dialog {
    id: root
    parent: Overlay.overlay
    anchors.centerIn: Overlay.overlay
    modal: true

    width: 460
    height: 260
    padding: 0
    clip: true
    standardButtons: Dialog.NoButton

    property string message: "Вы уверены?"
    property string confirmText: "Удалить"
    property int itemId: -1

    signal confirmed()

    background: Rectangle {
        color: "#FFFFFF"
        radius: 16
        border.color: "#E2E8F0"
        border.width: 1
    }

    header: Item {
        height: 60
        width: parent.width

        Text {
            text: "Подтверждение"
            font.pixelSize: 22
            font.bold: true
            color: "#2E3856"
            anchors.centerIn: parent
        }

        Rectangle {
            width: parent.width
            height: 1
            color: "#E2E8F0"
            anchors.bottom: parent.bottom
        }
    }

    contentItem: Item {
        ColumnLayout {
            anchors.fill: parent
            anchors.topMargin: 20
            anchors.bottomMargin: 25
            anchors.leftMargin: 35
            anchors.rightMargin: 35
            spacing: 15

            Text {
                text: root.message
                font.pixelSize: 16
                color: "#2E3856"
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
                Layout.fillWidth: true
            }

            Item { Layout.fillHeight: true }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 20

                Button {
                    text: "Отмена"
                    Layout.preferredWidth: 140
                    Layout.preferredHeight: 44
                    background: Rectangle { color: "#E2E8F0"; radius: 8 }
                    contentItem: Text {
                        text: parent.text
                        color: "#2E3856"
                        font.bold: true
                        font.pixelSize: 15
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: root.close()
                }

                Button {
                    text: root.confirmText
                    Layout.preferredWidth: 140
                    Layout.preferredHeight: 44
                    background: Rectangle { color: "#D32F2F"; radius: 8 }
                    contentItem: Text {
                        text: parent.text
                        color: "white"
                        font.bold: true
                        font.pixelSize: 15
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: {
                        root.close()
                        root.confirmed()
                    }
                }
            }
        }
    }
}
