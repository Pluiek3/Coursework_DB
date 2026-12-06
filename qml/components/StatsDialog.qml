import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Dialog {
    id: root
    parent: Overlay.overlay
    anchors.centerIn: Overlay.overlay
    modal: true
    width: 450
    height: 400
    padding: 0 
    clip: true 
    standardButtons: Dialog.NoButton 

    property string headerTitle: "Результаты"
    property string totalLabel: "Всего: "
    property string correctLabel: "Правильно: "
    property string incorrectLabel: "Ошибок: "
    property string percentLabel: "Успешность: "

    property string totalText: "0"
    property string correctText: "0"
    property string incorrectText: "0"
    property string percentText: "0%"

    // Сигнал для возврата
    signal goBackRequested()

    background: Rectangle { 
        color: "#FFFFFF"; radius: 20; border.color: "#E2E8F0"; border.width: 1 
    }

    header: Item {
        height: 80; width: parent.width
        Text { 
            text: root.headerTitle
            font.pixelSize: 24; font.bold: true; color: "#2E3856"; 
            anchors.centerIn: parent 
        }
        Rectangle { 
            width: parent.width; height: 1; color: "#E2E8F0"; anchors.bottom: parent.bottom 
        }
    }

    contentItem: ColumnLayout {
        spacing: 15
        Layout.topMargin: 25; Layout.bottomMargin: 30; Layout.leftMargin: 30; Layout.rightMargin: 30

        Text { 
            text: root.totalLabel + root.totalText; 
            font.pixelSize: 18; color: "#2E3856"; 
            Layout.alignment: Qt.AlignHCenter 
        }
        Text { 
            text: root.correctLabel + root.correctText; 
            font.pixelSize: 18; color: "#2E7D32"; font.bold: true; 
            Layout.alignment: Qt.AlignHCenter 
        }
        Text { 
            text: root.incorrectLabel + root.incorrectText; 
            font.pixelSize: 18; color: "#D32F2F"; font.bold: true; 
            Layout.alignment: Qt.AlignHCenter 
        }
        
        Rectangle { 
            Layout.fillWidth: true; height: 1; color: "#E2E8F0"; 
            Layout.topMargin: 5; Layout.bottomMargin: 5 
        }
        
        Text { 
            text: root.percentLabel + root.percentText; 
            font.pixelSize: 28; color: "#4255FF"; font.bold: true; 
            Layout.alignment: Qt.AlignHCenter 
        }

        Button {
            text: "Вернуться к модулю"
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 10
            padding: 14
            background: Rectangle { color: "#3EB489"; radius: 8 }
            contentItem: Text { 
                text: parent.text; color: "white"; font.bold: true; font.pixelSize: 16; 
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter 
            }
            onClicked: {
                root.close()
                root.goBackRequested()
            }
        }
    }
}
