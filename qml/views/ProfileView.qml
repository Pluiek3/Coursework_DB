import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    color: "#F4F6F8"

    Component.onCompleted: {
        if (typeof backend.loadProfileStats === "function") {
            backend.loadProfileStats()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 40
        spacing: 20

        Text {
            text: "Профиль: " + backend.currentUserName
            font.pixelSize: 32; font.bold: true; color: "#2E3856"
        }

        Text {
            text: "Прогресс по словарям"
            font.pixelSize: 20; font.bold: true; color: "#718096"
        }

        ListView {
            Layout.fillWidth: true
            Layout.preferredHeight: 220
            clip: true
            spacing: 8
            model: backend.dictionaryProgress

            delegate: Rectangle {
                width: ListView.view.width
                height: 70
                radius: 8
                color: "#FFFFFF"
                border.color: "#E2E8F0"

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: modelData.dictionary_name
                            font.pixelSize: 16; font.bold: true; color: "#2E3856"
                            Layout.fillWidth: true
                        }
                        Text {
                            text: modelData.completion_percent + "%"
                            font.pixelSize: 16; font.bold: true; color: "#3EB489"
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 8
                        radius: 4
                        color: "#E2E8F0"

                        Rectangle {
                            width: parent.width * (modelData.completion_percent / 100.0)
                            height: parent.height
                            radius: 4
                            color: "#3EB489"
                        }
                    }

                    Text {
                        text: "Выучено: " + modelData.learned_count +
                              " | Освоено: " + modelData.mastered_count +
                              " | Последнее занятие: " + modelData.last_studied_at
                        font.pixelSize: 12; color: "#718096"
                    }
                }
            }
        }

        Text {
            text: "Последние учебные сессии"
            font.pixelSize: 20; font.bold: true; color: "#718096"
        }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 8
            model: backend.studySessions

            delegate: Rectangle {
                width: ListView.view.width
                height: 56
                radius: 8
                color: "#FFFFFF"
                border.color: "#E2E8F0"

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 15

                    Text { text: modelData.mode; font.bold: true; color: "#4255FF"; Layout.preferredWidth: 120 }
                    Text { text: modelData.started_at; color: "#718096"; Layout.preferredWidth: 150 }
                    Text { text: "Слов: " + modelData.cards_studied; color: "#2E3856"; Layout.fillWidth: true }
                    Text { text: "✓ " + modelData.correct_count; color: "#2E7D32" }
                    Text { text: "✗ " + modelData.errors_count; color: "#D32F2F" }
                    Text { text: modelData.duration_sec + " сек"; color: "#718096" }
                }
            }
        }
    }
}
