import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

Rectangle {
    id: root
    color: "#F4F6F8"

    signal exerciseRequested(string mode)
    signal moduleDeleted()

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 40
        spacing: 20

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Text {
                text: "Модуль: " + backend.currentModuleName
                font.pixelSize: 32; font.bold: true; color: "#2E3856"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                elide: Text.ElideRight
                maximumLineCount: 1
            }

            Button {
                text: "Упражнения"
                font.pixelSize: 14
                padding: 8
                Layout.preferredHeight: 40
                background: Rectangle { color: "#4255FF"; radius: 8 }
                contentItem: Text {
                    text: parent.text; color: "white"; font.bold: true; font.pixelSize: 14
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                }
                onClicked: exerciseMenu.open()

                Menu {
                    id: exerciseMenu
                    y: parent.height

                    MenuItem {
                        text: "Прямой перевод"
                        onTriggered: root.exerciseRequested("direct")
                    }
                    MenuItem {
                        text: "Обратный перевод"
                        onTriggered: root.exerciseRequested("back")
                    }
                    MenuItem {
                        text: "Сопоставление"
                        onTriggered: root.exerciseRequested("match")
                    }
                }
            }

            Button {
                visible: backend.canEditCurrentDictionary
                text: "Удалить модуль"
                font.pixelSize: 14
                padding: 8
                Layout.preferredHeight: 40
                background: Rectangle { color: "#D32F2F"; radius: 8 }
                contentItem: Text {
                    text: parent.text; color: "white"; font.bold: true; font.pixelSize: 14
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                }
                onClicked: {
                    confirmDeleteModuleDialog.message =
                        "Удалить модуль «" + backend.currentModuleName +
                        "»? Карточки останутся в словаре."
                    confirmDeleteModuleDialog.open()
                }
            }

            Button {
                visible: backend.canEditCurrentDictionary
                text: "+ Добавить карточку"
                font.pixelSize: 14
                padding: 8
                Layout.preferredHeight: 40
                background: Rectangle { color: "#3EB489"; radius: 8 }
                contentItem: Text {
                    text: parent.text; color: "white"; font.bold: true; font.pixelSize: 14
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                }
                onClicked: {
                    cardDialog.isEditMode = false
                    cardDialog.cardId = -1
                    cardDialog.termField = ""
                    cardDialog.transField = ""
                    cardDialog.tagField = ""
                    cardDialog.open()
                }
            }
        }

        GridView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            cellWidth: width / 2
            cellHeight: 100
            model: backend.moduleCards

            delegate: Item {
                width: GridView.view.cellWidth
                height: GridView.view.cellHeight

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 5
                    radius: 8
                    color: "#FFFFFF"
                    border.color: "#E2E8F0"

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 15
                        spacing: 10

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 5

                            RowLayout {
                                Layout.fillWidth: true

                                Text {
                                    text: modelData.term
                                    font.pixelSize: 18; font.bold: true; color: "#2E3856"
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                Rectangle {
                                    visible: modelData.tags !== ""
                                    color: "#E2F0D9"; radius: 4
                                    width: tagText.implicitWidth + 10; height: 20
                                    Text {
                                        id: tagText
                                        anchors.centerIn: parent
                                        text: modelData.tags; color: "#2E7D32"; font.pixelSize: 10
                                    }
                                }
                            }

                            Text {
                                text: modelData.translation
                                font.pixelSize: 16; color: "#3EB489"
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                        }

                        RowLayout {
                            visible: backend.canEditCurrentDictionary
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                            spacing: 5

                            Button {
                                text: "✎"
                                flat: true
                                font.pixelSize: 16
                                onClicked: {
                                    cardDialog.isEditMode = true
                                    cardDialog.cardId = modelData.id
                                    cardDialog.termField = modelData.term
                                    cardDialog.transField = modelData.translation
                                    cardDialog.tagField = modelData.tags
                                    cardDialog.open()
                                }
                            }
                            Button {
                                text: "🗑"
                                flat: true
                                font.pixelSize: 16
                                onClicked: backend.deleteCard(modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }

    CardDialog {
        id: cardDialog
    }

    ConfirmDialog {
        id: confirmDeleteModuleDialog
        onConfirmed: {
            backend.deleteModule(backend.currentModuleId)
            root.moduleDeleted()
        }
    }
}
