import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import "../components"

Rectangle {
    id: root
    color: "#F4F6F8"

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 40
        spacing: 20
	
        RowLayout {
            Layout.fillWidth: true
            Text {
                text: "Модуль: " + backend.currentModuleName
                font.pixelSize: 36; font.bold: true; color: "#2E3856"
                Layout.fillWidth: true // Добавлено, чтобы текст растягивался и толкал кнопку вправо
            }
            
             Button {
                text: "+ Добавить карточку"
                font.pixelSize: 16
                padding: 12
                background: Rectangle { color: "#3EB489"; radius: 8 }
                contentItem: Text { 
                    text: parent.text; color: "white"; font: parent.font; 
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
        } 

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 10
            model: backend.moduleCards

            delegate: Rectangle {
                width: ListView.view.width; height: 80
                radius: 8; color: "#FFFFFF"
                border.color: "#E2E8F0"

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 15
                    spacing: 15
                    
                                        ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 5

                        RowLayout {
                            Text { 
                                text: modelData.term; 
                                font.pixelSize: 20; font.bold: true; color: "#2E3856" 
                            }
                            
                           
                            Rectangle {
                                visible: modelData.tags !== ""
                                color: "#E2F0D9"; radius: 4
                                width: tagText.implicitWidth + 10; height: 20
                                Text { 
                                    id: tagText; anchors.centerIn: parent; 
                                    text: modelData.tags; color: "#2E7D32"; font.pixelSize: 10 
                                }
                            }

                            
                            Item { Layout.fillWidth: true } 
                        }
                        Text { 
                            text: modelData.translation; 
                            
                            
                            font.pixelSize: 18; color: "#3EB489" 
                        }
                    }
                    
                     RowLayout {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        spacing: 5

                        Button {
                            text: "✎"
                            flat: true
                            font.pixelSize: 18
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
                            font.pixelSize: 18
                            onClicked: backend.deleteCard(modelData.id)
                        }
                    }
                }
            }
        }
    }

    CardDialog {
        id: cardDialog
    }
}
