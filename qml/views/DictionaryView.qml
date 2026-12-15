import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

Rectangle {
    id: root
    color: "#F4F6F8"

    signal moduleClicked(int moduleId, string moduleName)
    signal exerciseRequested(string mode)
    signal dictionaryDeleted()

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 40
        spacing: 20

        // Шапка словаря
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Text {
                text: backend.currentDictionaryName
                font.pixelSize: 28
                font.bold: true
                color: "#2E3856"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                elide: Text.ElideRight
                maximumLineCount: 1
            }

            Button {
                visible: backend.canEditCurrentDictionary
                text: "+ Модуль"
                font.pixelSize: 14
                padding: 8
                Layout.preferredHeight: 40
                background: Rectangle { color: "#3EB489"; radius: 8 }
                contentItem: Text {
                    text: parent.text; color: "white"; font.bold: true; font.pixelSize: 14
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                }
                onClicked: moduleDialog.open()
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
                onClicked: dictExerciseMenu.open()

                Menu {
                    id: dictExerciseMenu
                    y: parent.height
                    MenuItem {
                        text: "Прямой перевод"
                        onTriggered: {
                            backend.prepareDictionaryExercise()
                            root.exerciseRequested("direct")
                        }
                    }
                    MenuItem {
                        text: "Обратный перевод"
                        onTriggered: {
                            backend.prepareDictionaryExercise()
                            root.exerciseRequested("back")
                        }
                    }
                    MenuItem {
                        text: "Сопоставление"
                        onTriggered: {
                            backend.prepareDictionaryExercise()
                            root.exerciseRequested("match")
                        }
                    }
                }
            }

            Button {
                visible: backend.canEditCurrentDictionary
                text: "Удалить словарь"
                font.pixelSize: 14
                padding: 8
                Layout.preferredHeight: 40
                background: Rectangle { color: "#D32F2F"; radius: 8 }
                contentItem: Text {
                    text: parent.text; color: "white"; font.bold: true; font.pixelSize: 14
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                }
                onClicked: {
                    confirmDeleteDictDialog.message =
                        "Удалить словарь «" + backend.currentDictionaryName +
                        "» со всеми модулями и карточками?"
                    confirmDeleteDictDialog.open()
                }
            }
        }

        Text {
            text: "Модули словаря:"
            font.pixelSize: 18; font.bold: true; color: "#718096"
        }

        GridView {
            Layout.fillWidth: true
            Layout.preferredHeight: 130
            cellWidth: 200
            cellHeight: 110
            clip: true
            model: backend.dictionaryModules

            delegate: Rectangle {
                width: 180; height: 90; radius: 12
                color: "#FFFFFF"
                border.color: "#E2E8F0"

                Text {
                    anchors.centerIn: parent
                    text: modelData.name
                    font.pixelSize: 18; font.bold: true; color: "#3EB489"
                    width: parent.width - 36
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignHCenter
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: parent.border.color = "#3EB489"
                    onExited: parent.border.color = "#E2E8F0"
                    onClicked: root.moduleClicked(modelData.id, modelData.name)
                }

                Button {
                    visible: backend.canEditCurrentDictionary
                    text: "🗑"
                    flat: true
                    font.pixelSize: 14
                    padding: 2
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 4
                    z: 2
                    onClicked: {
                        confirmDeleteModuleDialog.itemId = modelData.id
                        confirmDeleteModuleDialog.message =
                            "Удалить модуль «" + modelData.name +
                            "»? Карточки останутся в словаре."
                        confirmDeleteModuleDialog.open()
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true; height: 1; color: "#E2E8F0"
            Layout.topMargin: 10; Layout.bottomMargin: 10
        }

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: "Все карточки в словаре:"
                font.pixelSize: 18; font.bold: true; color: "#718096"
                Layout.fillWidth: true
                elide: Text.ElideRight
                Layout.minimumWidth: 0
            }
            Text {
                text: "Всего: " + backend.dictionaryCards.length
                font.pixelSize: 14; color: "#718096"
            }
        }

        GridView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            cellWidth: width / 2
            cellHeight: 100
            model: backend.dictionaryCards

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

                            Text {
                                text: modelData.term
                                font.pixelSize: 18; font.bold: true; color: "#2E3856"
                                Layout.fillWidth: true
                                elide: Text.ElideRight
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

    ModuleDialog {
        id: moduleDialog
        dictionaryId: backend.currentDictionaryId
    }

    ConfirmDialog {
        id: confirmDeleteDictDialog
        onConfirmed: {
            backend.deleteDictionary(backend.currentDictionaryId)
            root.dictionaryDeleted()
        }
    }

    ConfirmDialog {
        id: confirmDeleteModuleDialog
        onConfirmed: backend.deleteModule(itemId)
    }
}
