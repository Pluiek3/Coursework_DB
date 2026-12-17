import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    color: "#F6F7FB"
    border.color: "#E2E8F0"
    border.width: 1

    signal viewRequested(string viewName)

    property bool isDictionariesExpanded: true
    property color titleColor: "#3EB489"

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 8

        Text {
            text: "Slovníček"
            font.pixelSize: 24; font.bold: true;
            color: root.titleColor
            Layout.bottomMargin: 10
        }

        Rectangle {
            Layout.fillWidth: true; height: 1; color: "#E2E8F0"
            Layout.bottomMargin: 10
        }

        NavItem { title: "Главная"; onClicked: root.viewRequested("home") }
        NavItem { title: "Профиль"; onClicked: root.viewRequested("profile") }
        NavItem {
            visible: backend.isAdmin || backend.isTeacher
            title: "Отчёты"
            onClicked: root.viewRequested("reports")
        }
        
	NavItem {
            visible: backend.isAdmin
            title: "Резервные копии"
            onClicked: root.viewRequested("backup")
        }

        Rectangle {
            Layout.fillWidth: true; height: 1; color: "#E2E8F0"
            Layout.topMargin: 10; Layout.bottomMargin: 10
        }

        // Заголовок раздела "Словари"
        Rectangle {
            Layout.fillWidth: true
            height: 36
            radius: 8
            color: "transparent"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 5
                spacing: 5

                Text {
                    text: "▶"
                    font.pixelSize: 12
                    color: "#718096"
                    rotation: root.isDictionariesExpanded ? 90 : 0
                    Behavior on rotation { NumberAnimation { duration: 150 } }
                }

                Text {
                    text: "Словари"
                    color: "#718096"
                    font.pixelSize: 14
                    font.bold: true
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onEntered: parent.color = "#E2E8F0"
                onExited: parent.color = "transparent"
                onClicked: root.isDictionariesExpanded = !root.isDictionariesExpanded
            }
        }

        // Список словарей и модулей
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4
            visible: root.isDictionariesExpanded

            Repeater {
                model: backend.dictionaries

                delegate: ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    property bool isExpanded: false

                    Rectangle {
                        Layout.fillWidth: true
                        height: 40
                        radius: 8
                        color: "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 5
                            spacing: 5

                            Text {
                                text: "▶"
                                font.pixelSize: 10
                                color: "#3EB489"
                                rotation: parent.parent.parent.isExpanded ? 90 : 0
                                Behavior on rotation { NumberAnimation { duration: 150 } }
                            }

                            Column {
                                Text { text: modelData.name; color: "#2E3856"; font.bold: true }
                                Text { text: modelData.language; color: "#718096"; font.pixelSize: 10 }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onEntered: parent.color = "#E2E8F0"
                            onExited: parent.color = "transparent"
                            onClicked: {
                                parent.parent.isExpanded = !parent.parent.isExpanded
                                if (parent.parent.isExpanded) {
                                    backend.selectDictionary(modelData.id)
                                    root.viewRequested("dictionary")
                                }
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        visible: parent.isExpanded
                        Layout.leftMargin: 20

                        Repeater {
                            model: parent.visible ? modelData.modules : null
                            delegate: ModuleItem {
                                title: modelData.name
                                onClicked: {
                                    backend.selectModule(modelData.id, modelData.name)
                                    root.viewRequested("module")
                                }
                            }
                        }
                    }
                }
            }

            Button {
                visible: root.isDictionariesExpanded && backend.canManageDictionaries
                text: "+ Добавить словарь"
                Layout.fillWidth: true
                Layout.topMargin: 4
                padding: 8
                background: Rectangle { color: "#E3F2FD"; radius: 8 }
                contentItem: Text {
                    text: parent.text
                    color: "#4255FF"
                    font.bold: true
                    font.pixelSize: 13
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                onClicked: dictionaryDialog.open()
            }
        }

        Item { Layout.fillHeight: true }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: "#E2E8F0"
            Layout.bottomMargin: 10
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                width: 36; height: 36; radius: 18
                color: "#3EB489"
                Text {
                    anchors.centerIn: parent
                    text: backend.currentUserName ? backend.currentUserName.charAt(0).toUpperCase() : "?"
                    color: "white"; font.bold: true; font.pixelSize: 18
                }
            }

            ColumnLayout {
                spacing: 0
                Layout.fillWidth: true
                Text {
                    text: backend.currentUserName
                    font.pixelSize: 14; font.bold: true; color: "#2E3856"
                    elide: Text.ElideRight
                }
                Text {
                    text: backend.currentUserRole !== ""
                          ? backend.currentUserRole
                          : "В сети"
                    font.pixelSize: 12; color: "#718096"
                }
            }

            Button {
                text: "Выход"
                flat: true
                font.pixelSize: 16
                onClicked: backend.logout()
                ToolTip.visible: hovered
                ToolTip.text: "Выйти"
            }
        }
    }

    DictionaryDialog {
        id: dictionaryDialog
    }
}
