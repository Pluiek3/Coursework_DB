import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Dialog {
    id: root
    parent: Overlay.overlay
    anchors.centerIn: Overlay.overlay
    modal: true

    width: 760
    height: 560
    padding: 0
    clip: true
    standardButtons: Dialog.NoButton

    property int cardId: -1

    background: Rectangle {
        color: "#FFFFFF"; radius: 16; border.color: "#E2E8F0"; border.width: 1
    }

    header: Item {
        height: 60; width: parent.width
        Text {
            text: "История изменений карточки"
            font.pixelSize: 20; font.bold: true; color: "#2E3856"
            anchors.centerIn: parent
        }
        Rectangle { width: parent.width; height: 1; color: "#E2E8F0"; anchors.bottom: parent.bottom }
    }

    contentItem: Item {
        ColumnLayout {
            anchors.fill: parent
            anchors.topMargin: 16
            anchors.bottomMargin: 16
            anchors.leftMargin: 24
            anchors.rightMargin: 24
            spacing: 10

            Text {
                text: backend.auditMessage
                font.pixelSize: 13; font.bold: true
                color: backend.lastError !== "" ? "#D32F2F" : "#2E7D32"
                visible: backend.auditMessage !== ""
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }

            ListView {
                id: historyList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: backend.auditHistory

                delegate: Rectangle {
                    width: historyList.width
                    height: 72
                    radius: 8
                    color: "#FFFFFF"
                    border.color: "#E2E8F0"

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 12

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 4

                            RowLayout {
                                spacing: 8
                                Text {
                                    text: modelData.operation
                                    font.bold: true; font.pixelSize: 13
                                    color: modelData.operation === "INSERT" ? "#2E7D32"
                                         : (modelData.operation === "DELETE" ? "#D32F2F" : "#4255FF")
                                }
                                Text {
                                    text: modelData.changed_at
                                    font.pixelSize: 12; color: "#718096"
                                }
                                Text {
                                    text: modelData.app_user_name !== ""
                                          ? ("пользователь: " + modelData.app_user_name)
                                          : ("БД: " + modelData.changed_by)
                                    font.pixelSize: 12; color: "#718096"
                                }
                            }

                            Text {
                                text: modelData.operation === "UPDATE"
                                      ? ("Было: " + modelData.old_term + " → " + modelData.old_translation +
                                         "   Стало: " + modelData.new_term + " → " + modelData.new_translation)
                                      : (modelData.operation === "DELETE"
                                            ? ("Удалено: " + modelData.old_term + " → " + modelData.old_translation)
                                            : ("Создано: " + modelData.new_term + " → " + modelData.new_translation))
                                font.pixelSize: 12
                                color: "#2E3856"
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                        }

                        Button {
                            visible: backend.canEditCurrentDictionary && modelData.operation !== "INSERT"
                            text: "Восстановить"
                            padding: 8
                            background: Rectangle { color: "#3EB489"; radius: 6 }
                            contentItem: Text {
                                text: parent.text; color: "white"; font.bold: true; font.pixelSize: 12
                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                            }
                            onClicked: backend.restoreAuditRecord(modelData.id)
                        }
                    }
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 20

                Button {
                    text: "Обновить"
                    Layout.preferredWidth: 150; Layout.preferredHeight: 40
                    background: Rectangle { color: "#E2E8F0"; radius: 8 }
                    contentItem: Text {
                        text: parent.text; color: "#2E3856"; font.bold: true
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: backend.loadCardHistory(root.cardId)
                }
                Button {
                    text: "Закрыть"
                    Layout.preferredWidth: 150; Layout.preferredHeight: 40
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

    onOpened: {
        backend.loadCardHistory(root.cardId)
    }
}
