import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Dialog {
    id: root
    parent: Overlay.overlay
    anchors.centerIn: Overlay.overlay
    modal: true

    width: 480
    height: 290
    padding: 0
    clip: true
    standardButtons: Dialog.NoButton

    property int dictionaryId: -1
    property string localError: ""

    background: Rectangle {
        color: "#FFFFFF"; radius: 16; border.color: "#E2E8F0"; border.width: 1
    }

    header: Item {
        height: 60; width: parent.width
        Text {
            text: "Новый модуль"; font.pixelSize: 20; font.bold: true; color: "#2E3856"
            anchors.centerIn: parent
        }
        Rectangle { width: parent.width; height: 1; color: "#E2E8F0"; anchors.bottom: parent.bottom }
    }

    contentItem: Item {
        ColumnLayout {
            anchors.fill: parent
            anchors.topMargin: 20; anchors.bottomMargin: 25
            anchors.leftMargin: 40; anchors.rightMargin: 40
            spacing: 12

            Text { text: "Название модуля:"; font.pixelSize: 14; color: "#718096" }

            TextField {
                id: nameInput
                placeholderText: "Например, Фрукты"
                Layout.preferredWidth: 400; Layout.preferredHeight: 46
                Layout.alignment: Qt.AlignHCenter
                padding: 12; font.pixelSize: 16
                background: Rectangle {
                    color: "#F8F9FA"; radius: 8
                    border.color: root.localError !== "" ? "#D32F2F" : "#E2E8F0"
                    border.width: root.localError !== "" ? 2 : 1
                }
                onAccepted: createBtn.clicked()
                onTextChanged: if (root.localError !== "") root.localError = ""
            }

            Text {
                text: root.localError
                color: "#D32F2F"; font.pixelSize: 13
                visible: root.localError !== ""
                Layout.alignment: Qt.AlignHCenter
            }

            Item { Layout.fillHeight: true }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 20

                Button {
                    text: "Отмена"
                    Layout.preferredWidth: 140; Layout.preferredHeight: 44
                    background: Rectangle { color: "#E2E8F0"; radius: 8 }
                    contentItem: Text {
                        text: parent.text; color: "#2E3856"; font.bold: true; font.pixelSize: 15
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: root.close()
                }

                Button {
                    id: createBtn
                    text: "Создать"
                    Layout.preferredWidth: 140; Layout.preferredHeight: 44
                    background: Rectangle { color: "#3EB489"; radius: 8 }
                    contentItem: Text {
                        text: parent.text; color: "white"; font.bold: true; font.pixelSize: 15
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: {
                        if (nameInput.text.trim() === "" || root.dictionaryId <= 0) {
                            root.localError = "Введите название модуля"
                            return
                        }

                        backend.clearError()
                        backend.createModule(root.dictionaryId, nameInput.text.trim())

                        if (backend.lastError !== "") {
                            root.localError = backend.lastError
                            return
                        }

                        nameInput.text = ""
                        root.close()
                    }
                }
            }
        }
    }

    onOpened: {
        root.localError = ""
        nameInput.text = ""
        backend.clearError()
        nameInput.forceActiveFocus()
    }
}
