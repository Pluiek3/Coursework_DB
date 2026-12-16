import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Dialog {
    id: root
    parent: Overlay.overlay
    anchors.centerIn: Overlay.overlay
    modal: true

    width: 540
    height: 550
    padding: 0
    clip: true
    standardButtons: Dialog.NoButton

    property bool isEditMode: false
    property int cardId: -1
    property alias termField: termInput.text
    property alias transField: transInput.text
    property alias tagField: tagInput.text
    property string localError: ""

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
            text: root.isEditMode ? "Редактировать карточку" : "Новая карточка"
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
            anchors.leftMargin: 40
            anchors.rightMargin: 40
            spacing: 10

            Text { text: "Термин (слово):"; font.pixelSize: 14; color: "#718096" }

            TextField {
                id: termInput
                placeholderText: "Например, Jablko"
                Layout.preferredWidth: 460
                Layout.preferredHeight: 46
                Layout.alignment: Qt.AlignHCenter
                padding: 12
                font.pixelSize: 16
                background: Rectangle {
                    color: "#F8F9FA"; radius: 8
                    border.color: root.localError !== "" ? "#D32F2F" : "#E2E8F0"
                    border.width: root.localError !== "" ? 2 : 1
                }
                onAccepted: transInput.forceActiveFocus()
                onTextChanged: if (root.localError !== "") root.localError = ""
            }

            Text { text: "Перевод:"; font.pixelSize: 14; color: "#718096"; Layout.topMargin: 4 }

            TextField {
                id: transInput
                placeholderText: "Например, Яблоко"
                Layout.preferredWidth: 460
                Layout.preferredHeight: 46
                Layout.alignment: Qt.AlignHCenter
                padding: 12
                font.pixelSize: 16
                background: Rectangle {
                    color: "#F8F9FA"; radius: 8
                    border.color: root.localError !== "" ? "#D32F2F" : "#E2E8F0"
                    border.width: root.localError !== "" ? 2 : 1
                }
                onAccepted: tagInput.forceActiveFocus()
                onTextChanged: if (root.localError !== "") root.localError = ""
            }

            Text { text: "Тег (необязательно):"; font.pixelSize: 14; color: "#718096"; Layout.topMargin: 4 }

            TextField {
                id: tagInput
                placeholderText: "Например, Фрукты"
                Layout.preferredWidth: 460
                Layout.preferredHeight: 46
                Layout.alignment: Qt.AlignHCenter
                padding: 12
                font.pixelSize: 16
                background: Rectangle { color: "#F8F9FA"; radius: 8; border.color: "#E2E8F0" }
                onAccepted: saveBtn.clicked()
            }

            Text {
                text: root.localError
                color: "#D32F2F"
                font.pixelSize: 13
                visible: root.localError !== ""
                Layout.alignment: Qt.AlignHCenter
            }

            Item { Layout.fillHeight: true }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 20

                Button {
                    text: "Отмена"
                    Layout.preferredWidth: 150
                    Layout.preferredHeight: 44
                    background: Rectangle { color: "#E2E8F0"; radius: 8 }
                    contentItem: Text {
                        text: parent.text; color: "#2E3856"; font.bold: true; font.pixelSize: 15
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: root.close()
                }

                Button {
                    id: saveBtn
                    text: root.isEditMode ? "Сохранить" : "Создать"
                    Layout.preferredWidth: 150
                    Layout.preferredHeight: 44
                    background: Rectangle { color: "#3EB489"; radius: 8 }
                    contentItem: Text {
                        text: parent.text; color: "white"; font.bold: true; font.pixelSize: 15
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: {
                        let term = termInput.text.trim()
                        let trans = transInput.text.trim()
                        let tag = tagInput.text.trim()

                        if (term === "" || trans === "") {
                            root.localError = "Заполните термин и перевод"
                            return
                        }

                        backend.clearError()
                        if (root.isEditMode && root.cardId > 0) {
                            backend.updateCard(root.cardId, term, trans, tag)
                        } else {
                            backend.createCard(term, trans, tag)
                        }

                        if (backend.lastError !== "") {
                            root.localError = backend.lastError
                            return
                        }

                        root.close()
                    }
                }
            }
        }
    }

    onOpened: {
        root.localError = ""
        backend.clearError()
        termInput.forceActiveFocus()
    }
}
