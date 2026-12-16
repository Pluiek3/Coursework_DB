import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Dialog {
    id: root
    parent: Overlay.overlay
    anchors.centerIn: Overlay.overlay
    modal: true

    width: 540
    height: 520
    padding: 0
    clip: true
    standardButtons: Dialog.NoButton

    property string localError: ""

    background: Rectangle {
        color: "#FFFFFF"; radius: 16; border.color: "#E2E8F0"; border.width: 1
    }

    header: Item {
        height: 60; width: parent.width
        Text {
            text: "Новый словарь"; font.pixelSize: 22; font.bold: true; color: "#2E3856"
            anchors.centerIn: parent
        }
        Rectangle { width: parent.width; height: 1; color: "#E2E8F0"; anchors.bottom: parent.bottom }
    }

    contentItem: Item {
        ColumnLayout {
            anchors.fill: parent
            anchors.topMargin: 20; anchors.bottomMargin: 25
            anchors.leftMargin: 40; anchors.rightMargin: 40
            spacing: 10

            Text { text: "Название словаря:"; font.pixelSize: 14; color: "#718096" }

            TextField {
                id: nameInput
                placeholderText: "Например, Чешский для начинающих"
                Layout.preferredWidth: 460; Layout.preferredHeight: 46
                Layout.alignment: Qt.AlignHCenter
                padding: 12; font.pixelSize: 16
                background: Rectangle {
                    color: "#F8F9FA"; radius: 8
                    border.color: root.localError !== "" ? "#D32F2F" : "#E2E8F0"
                    border.width: root.localError !== "" ? 2 : 1
                }
                onTextChanged: if (root.localError !== "") root.localError = ""
            }

            Text { text: "Исходный язык:"; font.pixelSize: 14; color: "#718096"; Layout.topMargin: 4 }

            TextField {
                id: srcInput
                placeholderText: "Например, Русский"
                Layout.preferredWidth: 460; Layout.preferredHeight: 46
                Layout.alignment: Qt.AlignHCenter
                padding: 12; font.pixelSize: 16
                background: Rectangle {
                    color: "#F8F9FA"; radius: 8
                    border.color: root.localError !== "" ? "#D32F2F" : "#E2E8F0"
                    border.width: root.localError !== "" ? 2 : 1
                }
                onTextChanged: if (root.localError !== "") root.localError = ""
            }

            Text { text: "Изучаемый язык:"; font.pixelSize: 14; color: "#718096"; Layout.topMargin: 4 }

            TextField {
                id: tgtInput
                placeholderText: "Например, Чешский"
                Layout.preferredWidth: 460; Layout.preferredHeight: 46
                Layout.alignment: Qt.AlignHCenter
                padding: 12; font.pixelSize: 16
                background: Rectangle {
                    color: "#F8F9FA"; radius: 8
                    border.color: root.localError !== "" ? "#D32F2F" : "#E2E8F0"
                    border.width: root.localError !== "" ? 2 : 1
                }
                onTextChanged: if (root.localError !== "") root.localError = ""
                onAccepted: createBtn.clicked()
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
                    Layout.preferredWidth: 150; Layout.preferredHeight: 44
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
                    Layout.preferredWidth: 150; Layout.preferredHeight: 44
                    background: Rectangle { color: "#3EB489"; radius: 8 }
                    contentItem: Text {
                        text: parent.text; color: "white"; font.bold: true; font.pixelSize: 15
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: {
                        if (nameInput.text.trim() === "" ||
                            srcInput.text.trim() === "" ||
                            tgtInput.text.trim() === "") {
                            root.localError = "Заполните все поля"
                            return
                        }

                        backend.clearError()
                        backend.createDictionary(
                            nameInput.text.trim(),
                            srcInput.text.trim(),
                            tgtInput.text.trim()
                        )

                        if (backend.lastError !== "") {
                            root.localError = backend.lastError
                            return
                        }

                        nameInput.text = ""
                        srcInput.text = ""
                        tgtInput.text = ""
                        root.close()
                    }
                }
            }
        }
    }

    onOpened: {
        root.localError = ""
        backend.clearError()
    }
}
