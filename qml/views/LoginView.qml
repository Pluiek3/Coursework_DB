import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    color: "#F4F6F8"

    ColumnLayout {
        anchors.centerIn: parent
        width: 400
        spacing: 20

        Text {
            text: "Slovníček"
            font.pixelSize: 48; font.bold: true; color: "#3EB489"
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: 20
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 360   // было 320
            radius: 16
            color: "#FFFFFF"
            border.color: "#E2E8F0"

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 30
                spacing: 15

                // Поле Имени
                TextField {
                    id: nameInput
                    placeholderText: "Имя пользователя"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 56   // было 50
                    height: 56
                    padding: 12
                    leftPadding: 14
                    rightPadding: 14
                    verticalAlignment: TextInput.AlignVCenter
                    font.pixelSize: 16
                    background: Rectangle {
                        color: "#F8F9FA"
                        radius: 8
                        // Подсветка красным при ошибке
                        border.color: backend.authError !== "" ? "#D32F2F" : "#E2E8F0"
                        border.width: backend.authError !== "" ? 2 : 1
                    }
                }

                // Поле Пароля
                TextField {
                    id: passInput
                    placeholderText: "Пароль"
                    echoMode: TextInput.Password
                    Layout.fillWidth: true
                    Layout.preferredHeight: 56   // было 50
                    height: 56
                    padding: 12
                    leftPadding: 14
                    rightPadding: 14
                    verticalAlignment: TextInput.AlignVCenter
                    font.pixelSize: 16
                    background: Rectangle {
                        color: "#F8F9FA"
                        radius: 8
                        // Подсветка красным при ошибке
                        border.color: backend.authError !== "" ? "#D32F2F" : "#E2E8F0"
                        border.width: backend.authError !== "" ? 2 : 1
                    }
                    onAccepted: loginButton.clicked()
                }

                // Текст ошибки
                Text {
                    text: backend.authError
                    color: "#D32F2F"
                    font.pixelSize: 14
                    visible: backend.authError !== ""
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: -5
                }

                Item { Layout.fillHeight: true }

                Button {
                    id: loginButton
                    text: "Войти"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 50   // было 40
                    height: 50
                    background: Rectangle { color: "#4255FF"; radius: 8 }
                    contentItem: Text {
                        text: parent.text
                        color: "white"
                        font.bold: true
                        font.pixelSize: 18
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: {
                        backend.login(nameInput.text, passInput.text)
                    }
                }

                Button {
                    text: "Зарегистрироваться"
                    Layout.fillWidth: true
                    height: 40
                    flat: true
                    contentItem: Text {
                        text: parent.text
                        color: "#718096"
                        font.pixelSize: 14
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: {
                        backend.register(nameInput.text, passInput.text)
                    }
                }
            }
        }
    }
}
