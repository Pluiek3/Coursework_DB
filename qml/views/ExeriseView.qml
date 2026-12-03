import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    color: "#F4F6F8"
    
    // Режим 
    property string mode: "direct" 

    property int currentIndex: 0
    property bool isAnswered: false
    property bool isCorrect: false

    property var cards: backend.moduleCards
    property var currentCard: (cards && cards.length > currentIndex) ? cards[currentIndex] : null

    Connections {
        target: backend
        function onDataChanged() {
            root.currentIndex = 0;
            root.isAnswered = false;
            if (answerInput) answerInput.text = "";
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        width: 600
        spacing: 20

        Text {
            text: backend.currentModuleName !== "" ? "Модуль: " + backend.currentModuleName : "Модуль не выбран"
            font.pixelSize: 24; font.bold: true; color: "#2E3856"
            Layout.alignment: Qt.AlignHCenter
        }

        Text {
            visible: backend.currentModuleName === ""
            text: "Пожалуйста, выберите модуль в левом меню."
            color: "#D32F2F"; font.pixelSize: 16
            Layout.alignment: Qt.AlignHCenter
        }

        // Карточка с заданием
        Rectangle {
            visible: currentCard !== null
            Layout.fillWidth: true
            height: 150
            radius: 12
            color: "white"
            border.color: "#E2E8F0"

            Column {
                anchors.centerIn: parent
                spacing: 10
                
                Text {
                    text: mode === "direct" ? currentCard?.term : currentCard?.translation
                    font.pixelSize: 32; font.bold: true; color: "#2E3856"
                    anchors.horizontalCenter: parent.horizontalCenter
                }
                Text {
                    text: mode === "direct" ? "Введите перевод:" : "Введите термин:"
                    font.pixelSize: 14; color: "#718096"
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }

        // Поле ввода и кнопка проверки
        RowLayout {
            visible: currentCard !== null && !isAnswered
            Layout.fillWidth: true
            spacing: 10

            TextField {
                id: answerInput
                Layout.fillWidth: true
                height: 50
                placeholderText: "Ваш ответ..."
                font.pixelSize: 18
                padding: 10
                background: Rectangle { color: "#F8F9FA"; radius: 8; border.color: "#E2E8F0" }
                onAccepted: checkAnswer()
            }

            Button {
                text: "Проверить"
                height: 50
                padding: 15
                background: Rectangle { color: "#3EB489"; radius: 8 }
                contentItem: Text { text: parent.text; color: "white"; font.bold: true; font.pixelSize: 16; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                onClicked: checkAnswer()
            }
        }

        // Результат проверки
        Text {
            visible: isAnswered
            text: isCorrect ? "Правильно!" : "Ошибка. Правильный ответ: " + (mode === "direct" ? currentCard?.translation : currentCard?.term)
            color: isCorrect ? "#2E7D32" : "#D32F2F"
            font.pixelSize: 18
            font.bold: true
            Layout.alignment: Qt.AlignHCenter
        }

        // Кнопка "Следующее слово"
        Button {
            visible: isAnswered && currentIndex < cards.length - 1
            text: "Следующее слово"
            padding: 15
            background: Rectangle { color: "#4255FF"; radius: 8 }
            contentItem: Text { text: parent.text; color: "white"; font.bold: true; font.pixelSize: 16 }
            Layout.alignment: Qt.AlignHCenter
            onClicked: {
                currentIndex++
                isAnswered = false
                answerInput.text = ""
                answerInput.forceActiveFocus()
            }
        }

        // Сообщение о завершении
        Text {
            visible: isAnswered && currentIndex >= cards.length - 1
            text: "Упражнение завершено! Вы молодец."
            font.pixelSize: 20
            font.bold: true
            color: "#3EB489"
            Layout.alignment: Qt.AlignHCenter
        }
    }

    // Функция проверки ответа
    function checkAnswer() {
        if (!currentCard || answerInput.text.trim() === "") return;
        
        isAnswered = true;
        let correctAnswer = mode === "direct" ? currentCard.translation : currentCard.term;
        
        // Сравниваем без учета регистра
        isCorrect = (answerInput.text.trim().toLowerCase() === correctAnswer.toLowerCase());
    }
}
