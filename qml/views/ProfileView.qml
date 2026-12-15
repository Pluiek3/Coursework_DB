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
        if (backend.isAdmin && typeof backend.loadAdminUsers === "function") {
            backend.loadAdminUsers()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 40
        spacing: 20

        Text {
            text: "Профиль: " + backend.currentUserName +
                  " (" + backend.currentUserRole + ")"
            font.pixelSize: 32; font.bold: true; color: "#2E3856"
        }

        // ---------- Смена пароля ----------
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 130
            radius: 12
            color: "#FFFFFF"
            border.color: "#E2E8F0"

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 15
                spacing: 10

                Text {
                    text: "Смена пароля"
                    font.pixelSize: 18; font.bold: true; color: "#2E3856"
                }

                RowLayout {
                    spacing: 10
                    Layout.fillWidth: true

                    TextField {
                        id: oldPass
                        placeholderText: "Текущий пароль"
                        echoMode: TextInput.Password
                        Layout.fillWidth: true
                        height: 40
                        padding: 8
                        background: Rectangle { color: "#F8F9FA"; radius: 8; border.color: "#E2E8F0" }
                    }
                    TextField {
                        id: newPass
                        placeholderText: "Новый пароль"
                        echoMode: TextInput.Password
                        Layout.fillWidth: true
                        height: 40
                        padding: 8
                        background: Rectangle { color: "#F8F9FA"; radius: 8; border.color: "#E2E8F0" }
                    }
                    Button {
                        text: "Изменить"
                        height: 40
                        padding: 10
                        background: Rectangle { color: "#4255FF"; radius: 8 }
                        contentItem: Text {
                            text: parent.text; color: "white"; font.bold: true
                            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        }
                        onClicked: {
                            if (oldPass.text === "" || newPass.text === "") return
                            backend.changePassword(oldPass.text, newPass.text)
                            oldPass.text = ""
                            newPass.text = ""
                        }
                    }
                }

                Text {
                    text: backend.profileMessage
                    color: backend.profileMessage.indexOf("успешно") >= 0 ? "#2E7D32" : "#D32F2F"
                    font.pixelSize: 13
                    visible: backend.profileMessage !== ""
                }
            }
        }

        // ---------- Админ-панель ----------
        Rectangle {
            visible: backend.isAdmin
            Layout.fillWidth: true
            Layout.preferredHeight: 240
            radius: 12
            color: "#FFFFFF"
            border.color: "#E2E8F0"

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 15
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "Пользователи"
                        font.pixelSize: 18; font.bold: true; color: "#2E3856"
                        Layout.fillWidth: true
                    }
                    Button {
                        text: "Обновить"
                        padding: 6
                        background: Rectangle { color: "#E2E8F0"; radius: 6 }
                        contentItem: Text { text: parent.text; color: "#2E3856" }
                        onClicked: backend.loadAdminUsers()
                    }
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: backend.adminUsers

                    delegate: Rectangle {
                        width: ListView.view.width
                        height: 46
                        radius: 8
                        color: modelData.is_blocked ? "#FFEBEE" : "#F8F9FA"
                        border.color: "#E2E8F0"

                        property bool isSelf: modelData.name === backend.currentUserName

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 10

                            Text {
                                text: modelData.name + (isSelf ? " (вы)" : "")
                                font.bold: true; color: "#2E3856"
                                Layout.fillWidth: true
                            }

                            ComboBox {
                                width: 120
                                height: 32
                                enabled: !isSelf
                                opacity: isSelf ? 0.6 : 1.0
                                model: ["student", "teacher", "admin"]
                                currentIndex: model.indexOf(modelData.role)
                                onActivated: (index) => {
                                    backend.adminSetRole(modelData.id, model[index])
                                }
                            }

                            Button {
                                enabled: !isSelf
                                opacity: isSelf ? 0.4 : 1.0
                                text: modelData.is_blocked ? "Разблокировать" : "Заблокировать"
                                padding: 6
                                background: Rectangle {
                                    color: modelData.is_blocked ? "#3EB489" : "#D32F2F"
                                    radius: 6
                                }
                                contentItem: Text {
                                    text: parent.text; color: "white"; font.bold: true
                                    horizontalAlignment: Text.AlignHCenter
                                }
                                onClicked: backend.adminSetBlocked(modelData.id, !modelData.is_blocked)
                            }
                        }
                    }
                }
            }
        }

        // ---------- Прогресс по словарям ----------
        Text {
            text: "Прогресс по словарям"
            font.pixelSize: 20; font.bold: true; color: "#718096"
        }

        ListView {
            Layout.fillWidth: true
            Layout.preferredHeight: 180
            clip: true
            spacing: 8
            model: backend.dictionaryProgress

            delegate: Rectangle {
                width: ListView.view.width
                height: 64
                radius: 8
                color: "#FFFFFF"
                border.color: "#E2E8F0"

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: modelData.dictionary_name
                            font.pixelSize: 15; font.bold: true; color: "#2E3856"
                            Layout.fillWidth: true
                        }
                        Text {
                            text: modelData.completion_percent + "%"
                            font.pixelSize: 15; font.bold: true; color: "#3EB489"
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 8; radius: 4; color: "#E2E8F0"

                        Rectangle {
                            width: parent.width * (modelData.completion_percent / 100.0)
                            height: parent.height; radius: 4; color: "#3EB489"
                        }
                    }

                    Text {
                        text: "Выучено: " + modelData.learned_count +
                              " | Освоено: " + modelData.mastered_count +
                              " | Последнее: " + modelData.last_studied_at
                        font.pixelSize: 11; color: "#718096"
                    }
                }
            }
        }

        // ---------- Последние сессии ----------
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
                height: 48
                radius: 8
                color: "#FFFFFF"
                border.color: "#E2E8F0"

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 12

                    Text { text: modelData.mode; font.bold: true; color: "#4255FF"; Layout.preferredWidth: 90 }
                    Text { text: modelData.started_at; color: "#718096"; Layout.preferredWidth: 140 }
                    Text { text: "Слов: " + modelData.cards_studied; color: "#2E3856"; Layout.fillWidth: true }
                    Text { text: "✓ " + modelData.correct_count; color: "#2E7D32" }
                    Text { text: "✗ " + modelData.errors_count; color: "#D32F2F" }
                    Text { text: modelData.duration_sec + " сек"; color: "#718096" }
                }
            }
        }
    }
}
