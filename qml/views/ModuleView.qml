import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

Rectangle {
    id: root
    color: "#F4F6F8"

    signal exerciseRequested(string mode)
    signal moduleDeleted()

    property string searchText: ""
    property string sortBy: "term"
    property string sortOrder: "asc"
    property int currentPage: 1

    Component.onCompleted: {
        currentPage = backend.mcPage
    }

    function applyFilters(page) {
        let p = page || 1
        currentPage = p
        backend.setModuleCardsParams(searchText, sortBy, sortOrder, p)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 40
        spacing: 16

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
                    MenuItem { text: "Прямой перевод"; onTriggered: root.exerciseRequested("direct") }
                    MenuItem { text: "Обратный перевод"; onTriggered: root.exerciseRequested("back") }
                    MenuItem { text: "Сопоставление"; onTriggered: root.exerciseRequested("match") }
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
            
             Button {
                visible: backend.canEditCurrentDictionary
                text: "Импорт"
                font.pixelSize: 14
                padding: 8
                Layout.preferredHeight: 40
                background: Rectangle { color: "#7B61FF"; radius: 8 }
                contentItem: Text {
                    text: parent.text; color: "white"; font.bold: true; font.pixelSize: 14
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                }
                onClicked: {
                    importDialog.moduleId = backend.currentModuleId
                    importDialog.selectedFilePath = ""
                    importDialog.open()
                }
            }
        }

        // Панель поиска/сортировки
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            TextField {
                id: searchField
                Layout.fillWidth: true
                height: 40
                padding: 10
                placeholderText: "Поиск по термину или переводу..."
                font.pixelSize: 14
                background: Rectangle { color: "#FFFFFF"; radius: 8; border.color: "#E2E8F0" }
                onTextChanged: {
                    root.searchText = text
                    debounceTimer.restart()
                }
                onAccepted: root.applyFilters(1)
            }

            ComboBox {
                width: 180
                height: 40
                model: [
                    { text: "Сортировка: термин", value: "term" },
                    { text: "Сортировка: перевод", value: "translation" }
                ]
                textRole: "text"
                currentIndex: 0
                onActivated: (index) => {
                    root.sortBy = model[index].value
                    root.applyFilters(1)
                }
            }

            ComboBox {
                width: 130
                height: 40
                model: [
                    { text: "По возрастанию", value: "asc" },
                    { text: "По убыванию", value: "desc" }
                ]
                textRole: "text"
                currentIndex: 0
                onActivated: (index) => {
                    root.sortOrder = model[index].value
                    root.applyFilters(1)
                }
            }
        }

        Timer {
            id: debounceTimer
            interval: 300
            repeat: false
            onTriggered: root.applyFilters(1)
        }

        // Счётчик и пагинация
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Text {
                text: "Найдено: " + backend.mcTotalCount
                font.pixelSize: 14; color: "#718096"
                Layout.fillWidth: true
            }

            Button {
                text: "‹ Назад"
                enabled: root.currentPage > 1
                opacity: enabled ? 1 : 0.4
                padding: 6
                background: Rectangle { color: "#E2E8F0"; radius: 6 }
                contentItem: Text { text: parent.text; color: "#2E3856"; font.bold: true }
                onClicked: root.applyFilters(root.currentPage - 1)
            }

            Text {
                text: "Стр. " + root.currentPage + " / " + backend.mcTotalPages
                font.pixelSize: 14; color: "#2E3856"; font.bold: true
            }

            Button {
                text: "Вперёд ›"
                enabled: root.currentPage < backend.mcTotalPages
                opacity: enabled ? 1 : 0.4
                padding: 6
                background: Rectangle { color: "#E2E8F0"; radius: 6 }
                contentItem: Text { text: parent.text; color: "#2E3856"; font.bold: true }
                onClicked: root.applyFilters(root.currentPage + 1)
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
                            Button {
                                text: "..."
                                flat: true
                                font.pixelSize: 16
                                onClicked: {
                                    auditDialog.cardId = modelData.id
                                    auditDialog.open()
                                }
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
    
    AuditHistoryDialog {
        id: auditDialog
    }
    
    ImportDialog {
        id: importDialog
    }

    ConfirmDialog {
        id: confirmDeleteModuleDialog
        onConfirmed: {
            backend.deleteModule(backend.currentModuleId)
            root.moduleDeleted()
        }
    }
}
