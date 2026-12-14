import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

Rectangle {
    id: root
    color: "#F4F6F8"
    
    signal goBackToModules()

    property string mode: "direct"
    property int currentIndex: 0
    property bool isAnswered: false
    property bool isCorrect: false

    property int correctCount: 0
    property int incorrectCount: 0

    property var cards: []
    property var currentCard: (cards && cards.length > currentIndex) ? cards[currentIndex] : null

    property int sessionId: -1
    property var sessionStartTime: 0

    Component.onCompleted: {
        shuffleCards()
        if (cards.length > 0) {
            sessionId = backend.startStudySession(mode)
            sessionStartTime = Date.now()
        }
    }

    function shuffleCards() {
        if (backend.moduleCards && backend.moduleCards.length > 0) {
            let arr = backend.moduleCards.slice();
            for (let i = arr.length - 1; i > 0; i--) {
                const j = Math.floor(Math.random() * (i + 1));
                [arr[i], arr[j]] = [arr[j], arr[i]];
            }
            cards = arr;
        } else {
            cards = [];
        }
        currentIndex = 0;
        isAnswered = false;
        correctCount = 0;
        incorrectCount = 0;
        if (answerInput) answerInput.text = "";
    }

    function finishSessionIfNeeded() {
        if (sessionId === -1) return;
        let studied = correctCount + incorrectCount;
        let duration = Math.max(0, Math.round((Date.now() - sessionStartTime) / 1000));
        backend.finishStudySession(sessionId, studied, correctCount, incorrectCount, duration);
        sessionId = -1;
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 40
        spacing: 20

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: backend.currentModuleName !== "" ? "Модуль: " + backend.currentModuleName : "Модуль не выбран"
                font.pixelSize: 24; font.bold: true; color: "#2E3856"
                Layout.fillWidth: true
            }
            Button {
                visible: currentCard !== null && !isAnswered
                text: "Прервать"
                padding: 10
                background: Rectangle { color: "#E2E8F0"; radius: 8 }
                contentItem: Text { 
                    text: parent.text; color: "#D32F2F"; font.bold: true; font.pixelSize: 14; 
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter 
                }
                onClicked: root.showStats()
            }
        }

        Item { Layout.fillHeight: true } 

        Text {
            visible: currentCard === null
            text: "Пожалуйста, выберите модуль с карточками в левом меню."
            color: "#D32F2F"; font.pixelSize: 18
            Layout.alignment: Qt.AlignHCenter
        }

        Rectangle {
            visible: currentCard !== null
            Layout.preferredWidth: 600
            Layout.preferredHeight: 150
            Layout.alignment: Qt.AlignHCenter
            radius: 12
            color: "white"
            border.color: "#E2E8F0"

            Column {
                anchors.centerIn: parent
                spacing: 10
                
                Text {
                    text: mode === "direct" ? (currentCard?.term || "") : (currentCard?.translation || "")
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

        ColumnLayout {
            visible: currentCard !== null && !isAnswered
            Layout.preferredWidth: 600
            Layout.alignment: Qt.AlignHCenter
            spacing: 15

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
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 250
                height: 50
                padding: 15
                background: Rectangle { color: "#3EB489"; radius: 8 }
                contentItem: Text { 
                    text: parent.text; color: "white"; font.bold: true; font.pixelSize: 16; 
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter 
                }
                onClicked: checkAnswer()
            }
        }

        Text {
            visible: isAnswered
            text: isCorrect ? "Правильно!" : "Ошибка. Правильный ответ: " + (mode === "direct" ? (currentCard?.translation || "") : (currentCard?.term || ""))
            color: isCorrect ? "#2E7D32" : "#D32F2F"
            font.pixelSize: 18; font.bold: true
            Layout.alignment: Qt.AlignHCenter
        }

        Button {
            visible: isAnswered
            text: currentIndex < cards.length - 1 ? "Следующее слово" : "Показать статистику"
            padding: 15
            background: Rectangle { color: "#4255FF"; radius: 8 }
            contentItem: Text { text: parent.text; color: "white"; font.bold: true; font.pixelSize: 16 }
            Layout.alignment: Qt.AlignHCenter
            onClicked: {
                if (currentIndex < cards.length - 1) {
                    currentIndex++
                    isAnswered = false
                    answerInput.text = ""
                    answerInput.forceActiveFocus()
                } else {
                    root.showStats()
                }
            }
        }

        Item { Layout.fillHeight: true } 
    }

    function checkAnswer() {
        if (!currentCard || answerInput.text.trim() === "") return;
        
        isAnswered = true;
        let correctAnswer = mode === "direct" ? currentCard.translation : currentCard.term;
        isCorrect = (answerInput.text.trim().toLowerCase() === correctAnswer.toLowerCase());

        if (isCorrect) correctCount++;
        else incorrectCount++;
    }

    function showStats() {
        finishSessionIfNeeded();

        let total = correctCount + incorrectCount;
        let percent = total === 0 ? 0 : Math.round((correctCount / total) * 100);
        
        statsDialog.totalText = total.toString();
        statsDialog.correctText = correctCount.toString();
        statsDialog.incorrectText = incorrectCount.toString();
        statsDialog.percentText = percent + "%";
        
        statsDialog.open();
    }

    StatsDialog {
        id: statsDialog
        headerTitle: "Результаты упражнения"
        onGoBackRequested: root.goBackToModules()
    }
}
