import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

Dialog {
    id: root
    parent: Overlay.overlay
    anchors.centerIn: Overlay.overlay
    modal: true

    width: 760
    height: 640
    padding: 0
    clip: true
    standardButtons: Dialog.NoButton

    property int moduleId: -1
    property string selectedFilePath: ""
    property string selectedFormat: "auto"
    property bool strictMode: false
    property var rejectedRows: []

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
            text: "Импорт карточек (CSV / JSON)"
            font.pixelSize: 20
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
            anchors.bottomMargin: 20
            anchors.leftMargin: 30
            anchors.rightMargin: 30
            spacing: 10

            Text {
                text: "Форматы: CSV с заголовком term,translation,tag; JSON — массив объектов или {\"cards\": [...]}."
                font.pixelSize: 12
                color: "#718096"
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                TextField {
                    id: pathField
                    Layout.fillWidth: true
                    Layout.preferredHeight: 40
                    padding: 10
                    placeholderText: "Путь к файлу..."
                    text: root.selectedFilePath
                    background: Rectangle { color: "#F8F9FA"; radius: 8; border.color: "#E2E8F0" }
                    onTextChanged: root.selectedFilePath = text
                }

                Button {
                    text: "Обзор..."
                    Layout.preferredHeight: 40
                    padding: 10
                    background: Rectangle { color: "#E2E8F0"; radius: 8 }
                    contentItem: Text {
                        text: parent.text; color: "#2E3856"; font.bold: true
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: fileDialog.open()
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Text { text: "Формат:"; color: "#718096"; font.pixelSize: 13 }

                ComboBox {
                    id: fmtCombo
                    Layout.preferredWidth: 160
                    Layout.preferredHeight: 36
                    model: [
                        { text: "Авто", value: "auto" },
                        { text: "CSV", value: "csv" },
                        { text: "JSON", value: "json" }
                    ]
                    textRole: "text"
                    currentIndex: 0
                    onActivated: (i) => root.selectedFormat = model[i].value
                }

                CheckBox {
                    text: "Строгий режим (откат при любой ошибке)"
                    checked: root.strictMode
                    onToggled: root.strictMode = checked
                }

                Item { Layout.fillWidth: true }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Button {
                    text: "Проверить (dry-run)"
                    enabled: root.selectedFilePath !== ""
                    opacity: enabled ? 1 : 0.4
                    padding: 10
                    background: Rectangle { color: "#4255FF"; radius: 8 }
                    contentItem: Text {
                        text: parent.text; color: "white"; font.bold: true; font.pixelSize: 13
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: {
                        backend.previewImportFromFile(
                            root.selectedFilePath, root.selectedFormat,
                            root.moduleId, root.strictMode
                        )
                        root.rejectedRows = backend.lastImportRejected || []
                    }
                }

                Button {
                    text: "Импортировать"
                    enabled: root.selectedFilePath !== ""
                    opacity: enabled ? 1 : 0.4
                    padding: 10
                    background: Rectangle { color: "#3EB489"; radius: 8 }
                    contentItem: Text {
                        text: parent.text; color: "white"; font.bold: true; font.pixelSize: 13
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: {
                        backend.importCardsFromFile(
                            root.selectedFilePath, root.selectedFormat,
                            root.moduleId, root.strictMode
                        )
                        root.rejectedRows = backend.lastImportRejected || []
                    }
                }

                Item { Layout.fillWidth: true }
            }

            Text {
                text: backend.lastImportMessage
                color: backend.lastImportStatus === "error" ? "#D32F2F"
                     : (backend.lastImportStatus === "partial" ? "#F57C00" : "#2E7D32")
                font.pixelSize: 13
                font.bold: true
                visible: backend.lastImportMessage !== ""
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }

            Text {
                text: root.rejectedRows.length > 0
                      ? "Отклонённые строки (" + root.rejectedRows.length + "):"
                      : ""
                visible: root.rejectedRows.length > 0
                font.pixelSize: 13
                font.bold: true
                color: "#2E3856"
            }

            ListView {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(root.rejectedRows.length * 50, 220)
                clip: true
                spacing: 4
                visible: root.rejectedRows.length > 0
                model: root.rejectedRows

                delegate: Rectangle {
                    width: ListView.view.width
                    height: 44
                    radius: 6
                    color: "#FFF8E1"
                    border.color: "#FFE082"

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 2

                        Text {
                            text: "Строка " + modelData.row + ": " +
                                  modelData.term + " → " + modelData.translation
                            font.pixelSize: 12
                            font.bold: true
                            color: "#2E3856"
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }
                        Text {
                            text: modelData.reasons
                            font.pixelSize: 11
                            color: "#D32F2F"
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }
                    }
                }
            }

            Item { Layout.fillHeight: true }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 20

                Button {
                    text: "Закрыть"
                    Layout.preferredWidth: 150
                    Layout.preferredHeight: 40
                    background: Rectangle { color: "#E2E8F0"; radius: 8 }
                    contentItem: Text {
                        text: parent.text; color: "#2E3856"; font.bold: true
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: root.close()
                }
            }
        }
    }

    FileDialog {
        id: fileDialog
        title: "Выберите файл для импорта"
        fileMode: FileDialog.OpenFile
        nameFilters: ["CSV файлы (*.csv)", "JSON файлы (*.json)", "Все файлы (*)"]
        onAccepted: {
            root.selectedFilePath = selectedFile.toString()
        }
    }

    onOpened: {
        backend.clearImportResult()
        backend.clearError()
        root.rejectedRows = []
    }
}
