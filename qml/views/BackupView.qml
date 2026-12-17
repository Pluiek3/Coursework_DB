import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    color: "#F4F6F8"

    Component.onCompleted: {
        if (typeof backend.loadBackupLogs === "function")
            backend.loadBackupLogs()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 40
        spacing: 16

        Text {
            text: "Резервное копирование"
            font.pixelSize: 32; font.bold: true; color: "#2E3856"
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Button {
                text: "Создать резервную копию"
                padding: 10
                background: Rectangle { color: "#3EB489"; radius: 8 }
                contentItem: Text {
                    text: parent.text; color: "white"; font.bold: true; font.pixelSize: 14
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                }
                onClicked: backend.runBackup()
            }

            Button {
                text: "Проверить восстановление последней копии"
                padding: 10
                background: Rectangle { color: "#4255FF"; radius: 8 }
                contentItem: Text {
                    text: parent.text; color: "white"; font.bold: true; font.pixelSize: 14
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                }
                onClicked: backend.verifyLastBackup()
            }

            Button {
                text: "Обновить журнал"
                padding: 10
                background: Rectangle { color: "#E2E8F0"; radius: 8 }
                contentItem: Text {
                    text: parent.text; color: "#2E3856"; font.bold: true; font.pixelSize: 14
                }
                onClicked: backend.loadBackupLogs()
            }
        }

        Text {
            text: backend.backupMessage
            font.pixelSize: 13; color: "#718096"
            visible: backend.backupMessage !== ""
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        Text {
            text: backend.lastError
            font.pixelSize: 13; color: "#D32F2F"
            visible: backend.lastError !== ""
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        ListView {
            id: logList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 4
            model: backend.backupLogs

            header: Rectangle {
                width: logList.width
                height: 36
                color: "#E2E8F0"
                radius: 6

                Row {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 10

                    Text { text: "ID"; font.bold: true; font.pixelSize: 12; width: 40; color: "#2E3856" }
                    Text { text: "Операция"; font.bold: true; font.pixelSize: 12; width: 80; color: "#2E3856" }
                    Text { text: "Начата"; font.bold: true; font.pixelSize: 12; width: 150; color: "#2E3856" }
                    Text { text: "Статус"; font.bold: true; font.pixelSize: 12; width: 80; color: "#2E3856" }
                    Text { text: "Файл"; font.bold: true; font.pixelSize: 12; width: 190; color: "#2E3856" }
                    Text { text: "Размер"; font.bold: true; font.pixelSize: 12; width: 90; color: "#2E3856" }
                    Text { text: "Пользователь"; font.bold: true; font.pixelSize: 12; width: 90; color: "#2E3856" }
                    Text { text: "Remote"; font.bold: true; font.pixelSize: 12; width: 80; color: "#2E3856" }
                }
            }

            delegate: Rectangle {
                width: logList.width
                height: 42
                color: "#FFFFFF"
                border.color: "#E2E8F0"
                radius: 6

                Row {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 10

                    Text { text: modelData.id; font.pixelSize: 12; width: 40; color: "#2E3856" }
                    Text { text: modelData.operation; font.pixelSize: 12; width: 80; color: "#2E3856" }
                    Text { text: modelData.started_at; font.pixelSize: 12; width: 150; color: "#2E3856" }
                    Text {
                        text: modelData.status
                        font.pixelSize: 12; width: 80; font.bold: true
                        color: modelData.status === "success" ? "#2E7D32"
                             : (modelData.status === "error" ? "#D32F2F" : "#718096")
                    }
                    Text { text: modelData.file_name; font.pixelSize: 12; width: 190; elide: Text.ElideMiddle; color: "#2E3856" }
                    Text { text: modelData.file_size; font.pixelSize: 12; width: 90; color: "#2E3856" }
                    Text { text: modelData.user; font.pixelSize: 12; width: 90; color: "#2E3856" }
                    Text { text: modelData.remote_status; font.pixelSize: 12; width: 80; color: "#2E3856" }
                }
            }
        }
    }
}
