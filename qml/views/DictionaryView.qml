import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

Rectangle {
    id: root
    color: "#F4F6F8"

    signal moduleClicked(int moduleId, string moduleName)
    signal exerciseRequested(string mode)

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 40
        spacing: 20

        // Шапка
        RowLayout {
            Layout.fillWidth: true
            
            Text {
                text: "Словарь: " + backend.currentDictionaryName
                font.pixelSize: 36; font.bold: true; color: "#2E3856"
                Layout.fillWidth: true
            }

            // Кнопка Упражнения
            Button {
                text: "Упражнения"
                font.pixelSize: 16
                padding: 12
                background: Rectangle { color: "#4255FF"; radius: 8 }
                contentItem: Text { 
                    text: parent.text; color: "white"; font: parent.font; 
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
        }

        // Секция модулей
        Text { text: "Модули словаря:"; font.pixelSize: 18; font.bold: true; color: "#718096" }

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
                Text { anchors.centerIn: parent; text: modelData.name; font.pixelSize: 18; font.bold: true; color: "#3EB489" }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: parent.border.color = "#3EB489"
                    onExited: parent.border.color = "#E2E8F0"
                    onClicked: root.moduleClicked(modelData.id, modelData.name)
                }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: "#E2E8F0"; Layout.topMargin: 10; Layout.bottomMargin: 10 }

        RowLayout {
            Layout.fillWidth: true
            Text { text: "Все карточки в словаре:"; font.pixelSize: 18; font.bold: true; color: "#718096"; Layout.fillWidth: true }
            Text { text: "Всего: " + backend.dictionaryCards.length; font.pixelSize: 14; color: "#718096" }
        }

        GridView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            
            // Настройки для двух столбцов
            cellWidth: width / 2
            cellHeight: 100 
            
            model: backend.dictionaryCards

            delegate: Item {
                width: GridView.view.cellWidth
                height: GridView.view.cellHeight

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 5 // Отступы между карточками
                    radius: 8
                    color: "#FFFFFF"
                    border.color: "#E2E8F0"

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 15
                        spacing: 10
                        
                        // Левая часть: Термин сверху, Перевод снизу
                        ColumnLayout {
                            Layout.fillWidth: true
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

                        // Правая часть: Кнопки
                        RowLayout {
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
                                onClicked: {
                                    backend.deleteCard(modelData.id)
                                    backend.selectDictionary(backend.currentDictionaryId)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    // Диалог добавления/редактирования
    CardDialog {
        id: cardDialog
        onAccepted: {
            if (isEditMode) {
                backend.updateCard(cardId, termField, transField, tagField)
                backend.selectDictionary(backend.currentDictionaryId)
            } else {
                backend.createCard(termField, transField, tagField)
                backend.selectDictionary(backend.currentDictionaryId)
            }
        }
    }
}
