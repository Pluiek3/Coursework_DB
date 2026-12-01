import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Dialog {
    id: root
    parent: Overlay.overlay
    anchors.centerIn: Overlay.overlay
    modal: true
    
    width: 512 
    height: 330 

    title: isEditMode ? "Редактировать карточку" : "Новая карточка"
    standardButtons: Dialog.Ok | Dialog.Cancel

    property bool isEditMode: false
    property int cardId: -1
    property alias termField: termInput.text
    property alias transField: transInput.text
    property alias tagField: tagInput.text

    // Фон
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
            anchors.fill: parent
            text: root.title
            font.pixelSize: 22
            font.bold: true
            color: "#2E3856"
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        
        Rectangle {
            width: parent.width
            height: 1
            color: "#E2E8F0"
            anchors.bottom: parent.bottom
        }
    }

    // Контент
    contentItem: ColumnLayout {
        spacing: 20
        Layout.margins: 25

        TextField { 
            id: termInput
            placeholderText: "Термин (слово)"
            Layout.preferredWidth: 500 
            Layout.preferredHeight: 50
            padding: 14
            font.pixelSize: 16
            background: Rectangle { 
                color: "#F8F9FA"; radius: 8; border.color: "#E2E8F0" 
            }
        }
        
        TextField { 
            id: transInput
            placeholderText: "Перевод"
            Layout.preferredWidth: 500 
            Layout.preferredHeight: 50
            padding: 14
            font.pixelSize: 16
            background: Rectangle { 
                color: "#F8F9FA"; radius: 8; border.color: "#E2E8F0" 
            }
        }
        
        TextField { 
            id: tagInput
            placeholderText: "Тег (необязательно)"
            Layout.preferredWidth: 500 
            Layout.preferredHeight: 50
            padding: 14
            font.pixelSize: 16
            background: Rectangle { 
                color: "#F8F9FA"; radius: 8; border.color: "#E2E8F0" 
            }
        }
        
        Item { Layout.fillHeight: true } 
    }

    onAccepted: {
        if (isEditMode) {
            backend.updateCard(cardId, termInput.text, transInput.text, tagInput.text)
        } else {
            backend.createCard(termInput.text, transInput.text, tagInput.text)
        }
    }
}
