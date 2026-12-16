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

    // Состояние карточек словаря
    property string dcSearch: ""
    property string dcSort: "term"
    property string dcOrder: "asc"
    property int dcPage: 1

    // Состояние модулей словаря
    property string dmSearch: ""
    property string dmOrder: "asc"
    property int dmPage: 1

    function applyDcFilters(page) {
        let p = page || 1
        dcPage = p
        backend.setDictionaryCardsParams(dcSearch, dcSort, dcOrder, p)
    }

    function applyDmFilters(page) {
        let p = page || 1
        dmPage = p
        backend.setDictionaryModulesParams(dmSearch, "name", dmOrder, p)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 40
        spacing: 14

        // Шапка словаря
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Text {
                text: backend.currentDictionaryName
                font.pixelSize: 28; font.bold: true; color: "#2E3856"
                Layout.fillWidth: true; Layout.minimumWidth: 0
                elide: Text.ElideRight; maximumLineCount: 1
            }

            Button {
                visible: backend.canEditCurrentDictionary
                text: "+ Модуль"
                font.pixelSize: 14; padding: 8; Layout.preferredHeight: 40
                background: Rectangle { color: "#3EB489"; radius: 8 }
                contentItem: Text {
                    text: parent.text; color: "white"; font.bold: true; font.pixelSize: 14
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                }
                onClicked: moduleDialog.open()
            }

            Button {
                text: "Упражнения"
                font.pixelSize: 14; padding: 8; Layout.preferredHeight: 40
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
                font.pixelSize: 14; padding: 8; Layout.preferredHeight: 40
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

        // ---------- Модули словаря ----------
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Text {
                text: "Модули словаря:"
                font.pixelSize: 18; font.bold: true; color: "#718096"
                Layout.fillWidth: true
            }

            TextField {
                id: dmSearchField
                width: 240; height: 34
                padding: 8
                placeholderText: "Поиск модуля..."
                font.pixelSize: 13
                background: Rectangle { color: "#FFFFFF"; radius: 8; border.color: "#E2E8F0" }
                onTextChanged: {
                    root.dmSearch = text
                    dmDebounce.restart()
                }
            }

            ComboBox {
                width: 130; height: 34
                model: [
                    { text: "А → Я", value: "asc" },
                    { text: "Я → А", value: "desc" }
                ]
                textRole: "text"
                currentIndex: 0
                onActivated: (index) => {
                    root.dmOrder = model[index].value
                    root.applyDmFilters(1)
                }
            }

            Text {
                text: "Стр. " + root.dmPage + " / " + backend.dmTotalPages
                font.pixelSize: 13; color: "#2E3856"
            }
            Button {
                text: "‹"
                enabled: root.dmPage > 1
                opacity: enabled ? 1 : 0.4
                padding: 4
                background: Rectangle { color: "#E2E8F0"; radius: 6 }
                contentItem: Text { text: parent.text; color: "#2E3856"; font.bold: true }
                onClicked: root.applyDmFilters(root.dmPage - 1)
            }
            Button {
                text: "›"
                enabled: root.dmPage < backend.dmTotalPages
                opacity: enabled ? 1 : 0.4
                padding: 4
                background: Rectangle { color: "#E2E8F0"; radius: 6 }
                contentItem: Text { text: parent.text; color: "#2E3856"; font.bold: true }
                onClicked: root.applyDmFilters(root.dmPage + 1)
            }
        }

        Timer {
            id: dmDebounce
            interval: 300; repeat: false
            onTriggered: root.applyDmFilters(1)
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
            Layout.topMargin: 6; Layout.bottomMargin: 6
        }

        // ---------- Все карточки словаря ----------
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Text {
                text: "Все карточки в словаре:"
                font.pixelSize: 18; font.bold: true; color: "#718096"
                Layout.fillWidth: true
            }

            Text {
                text: "Найдено: " + backend.dcTotalCount
                font.pixelSize: 14; color: "#718096"
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            TextField {
                id: dcSearchField
                Layout.fillWidth: true
                height: 38
                padding: 10
                placeholderText: "Поиск по термину или переводу..."
                font.pixelSize: 14
                background: Rectangle { color: "#FFFFFF"; radius: 8; border.color: "#E2E8F0" }
                onTextChanged: {
                    root.dcSearch = text
                    dcDebounce.restart()
                }
            }

            ComboBox {
                width: 180; height: 38
                model: [
                    { text: "Сортировка: термин", value: "term" },
                    { text: "Сортировка: перевод", value: "translation" }
                ]
                textRole: "text"
                currentIndex: 0
                onActivated: (index) => {
                    root.dcSort = model[index].value
                    root.applyDcFilters(1)
                }
            }

            ComboBox {
                width: 130; height: 38
                model: [
                    { text: "А → Я", value: "asc" },
                    { text: "Я → А", value: "desc" }
                ]
                textRole: "text"
                currentIndex: 0
                onActivated: (index) => {
                    root.dcOrder = model[index].value
                    root.applyDcFilters(1)
                }
            }
        }

        Timer {
            id: dcDebounce
            interval: 300; repeat: false
            onTriggered: root.applyDcFilters(1)
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Item { Layout.fillWidth: true }

            Button {
                text: "‹ Назад"
                enabled: root.dcPage > 1
                opacity: enabled ? 1 : 0.4
                padding: 6
                background: Rectangle { color: "#E2E8F0"; radius: 6 }
                contentItem: Text { text: parent.text; color: "#2E3856"; font.bold: true }
                onClicked: root.applyDcFilters(root.dcPage - 1)
            }

            Text {
                text: "Стр. " + root.dcPage + " / " + backend.dcTotalPages
                font.pixelSize: 14; color: "#2E3856"; font.bold: true
            }

            Button {
                text: "Вперёд ›"
                enabled: root.dcPage < backend.dcTotalPages
                opacity: enabled ? 1 : 0.4
                padding: 6
                background: Rectangle { color: "#E2E8F0"; radius: 6 }
                contentItem: Text { text: parent.text; color: "#2E3856"; font.bold: true }
                onClicked: root.applyDcFilters(root.dcPage + 1)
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

    CardDialog { id: cardDialog }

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
