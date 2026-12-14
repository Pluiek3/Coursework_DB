import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    color: "#F4F6F8"

    property string currentState: "dashboard"
    
    property var srsCards: []
    property int currentIndex: 0
    property var currentCard: (srsCards.length > currentIndex) ? srsCards[currentIndex] : null
    
    property bool isAnswered: false
    property bool isCorrect: false

    property int srsCorrect: 0
    property int srsIncorrect: 0
    property int sessionId: -1
    property var sessionStartTime: 0

    Component.onCompleted: {
        if (typeof backend.load_srs_stats === "function") {
            backend.load_srs_stats()
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        visible: root.currentState === "dashboard"
        spacing: 30

        Text {
            text: "Повторенье — мать ученья"
            font.pixelSize: 32
            font.bold: true
            color: "#2E3856"
            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
        }

        Rectangle {
            Layout.preferredWidth: 400
            Layout.preferredHeight: 180
            radius: 16
            color: "#FFFFFF"
            border.color: "#E2E8F0"

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 15

                Text {
                    text: "На сегодня осталось повторить:"
                    font.pixelSize: 18
                    color: "#718096"
                    Layout.alignment: Qt.AlignHCenter
                }

                Text {
                    text: (typeof backend.dueCardsCount !== "undefined") ? backend.dueCardsCount : "0"
                    font.pixelSize: 48
                    font.bold: true
                    color: "#3EB489"
                    Layout.alignment: Qt.AlignHCenter
                }

                Button {
                    text: "Начать повторение"
                    padding: 15
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 250
                    background: Rectangle { color: "#4255FF"; radius: 8 }
                    contentItem: Text { 
                        text: parent.text; color: "white"; font.bold: true; font.pixelSize: 18; 
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter 
                    }
                    onClicked: {
                        if (typeof backend.load_cards_for_review === "function") {
                            backend.load_cards_for_review()
                        }
                        root.srsCards = backend.srsCards || []
                        root.currentIndex = 0
                        root.srsCorrect = 0
                        root.srsIncorrect = 0
                        root.sessionId = -1
                        root.isAnswered = false
                        if (root.srsCards.length > 0) {
                            root.sessionId = backend.startStudySession("srs")
                            root.sessionStartTime = Date.now()
                            root.currentState = "review"
                        } else {
                            root.currentState = "finished"
                        }
                    }
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 40
        visible: root.currentState === "review"
        spacing: 20

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: "Интервальное повторение"
                font.pixelSize: 24; font.bold: true; color: "#2E3856"
                Layout.fillWidth: true
            }
            Text {
                text: (root.currentIndex + 1) + " / " + root.srsCards.length
                font.pixelSize: 20; font.bold: true; color: "#718096"
            }
            Button {
                text: "Выйти"
                padding: 10
                background: Rectangle { color: "#E2E8F0"; radius: 8 }
                contentItem: Text { text: parent.text; color: "#D32F2F"; font.bold: true; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                onClicked: {
                    root.finishSrsSession()
                    root.currentState = "dashboard"
                }
            }
        }

        Item { Layout.fillHeight: true }

        Rectangle {
            visible: root.currentCard !== null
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
                    text: root.currentCard?.term || ""
                    font.pixelSize: 32; font.bold: true; color: "#2E3856"
                    anchors.horizontalCenter: parent.horizontalCenter
                }
                Text {
                    text: "Введите перевод:"
                    font.pixelSize: 14; color: "#718096"
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }

        ColumnLayout {
            visible: root.currentCard !== null && !root.isAnswered
            Layout.preferredWidth: 600
            Layout.alignment: Qt.AlignHCenter
            spacing: 15

            TextField {
                id: srsInput
                Layout.fillWidth: true
                height: 50
                placeholderText: "Ваш ответ..."
                font.pixelSize: 18
                padding: 10
                background: Rectangle { color: "#F8F9FA"; radius: 8; border.color: "#E2E8F0" }
                onAccepted: checkSrsAnswer()
            }

            Button {
                text: "Проверить"
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 250
                height: 50
                background: Rectangle { color: "#3EB489"; radius: 8 }
                contentItem: Text { 
                    text: parent.text; color: "white"; font.bold: true; font.pixelSize: 16; 
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter 
                }
                onClicked: checkSrsAnswer()
            }
        }

        Text {
            visible: root.isAnswered
            text: root.isCorrect ? "Правильно!" : "Ошибка. Правильный ответ: " + (root.currentCard?.translation || "")
            color: root.isCorrect ? "#2E7D32" : "#D32F2F"
            font.pixelSize: 18; font.bold: true
            Layout.alignment: Qt.AlignHCenter
        }

        Button {
            visible: root.isAnswered
            text: root.currentIndex < root.srsCards.length - 1 ? "Следующая карточка" : "Завершить"
            padding: 15
            background: Rectangle { color: "#4255FF"; radius: 8 }
            contentItem: Text { text: parent.text; color: "white"; font.bold: true; font.pixelSize: 16 }
            Layout.alignment: Qt.AlignHCenter
            onClicked: {
                if (root.currentIndex < root.srsCards.length - 1) {
                    root.currentIndex++
                    root.isAnswered = false
                    srsInput.text = ""
                    srsInput.forceActiveFocus()
                } else {
                    root.finishSrsSession()
                    root.currentState = "finished"
                    if (typeof backend.load_srs_stats === "function") {
                        backend.load_srs_stats() 
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }
    }

    ColumnLayout {
        anchors.centerIn: parent
        visible: root.currentState === "finished"
        spacing: 20

        Text {
            text: "!!!"
            font.pixelSize: 64
            Layout.alignment: Qt.AlignHCenter
        }
        Text {
            text: "Вы выполнили норму на сегодня!"
            font.pixelSize: 28; font.bold: true; color: "#3EB489"
            Layout.alignment: Qt.AlignHCenter
        }
        Text {
            text: "Возвращайтесь завтра для новых повторений."
            font.pixelSize: 18; color: "#718096"
            Layout.alignment: Qt.AlignHCenter
        }
        Button {
            text: "На главную"
            padding: 15
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 200
            background: Rectangle { color: "#4255FF"; radius: 8 }
            contentItem: Text { 
                text: parent.text; color: "white"; font.bold: true; font.pixelSize: 16; 
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter 
            }
            onClicked: root.currentState = "dashboard"
        }
    }

    function checkSrsAnswer() {
        if (!root.currentCard || srsInput.text.trim() === "") return;
        
        root.isAnswered = true;
        let correctAnswer = root.currentCard.translation;
        root.isCorrect = (srsInput.text.trim().toLowerCase() === correctAnswer.toLowerCase());

        if (root.isCorrect) root.srsCorrect++;
        else root.srsIncorrect++;

        if (typeof backend.processReview === "function") {
            backend.processReview(root.currentCard.id, root.isCorrect)
        }
    }

    function finishSrsSession() {
        if (root.sessionId === -1) return;
        let studied = root.srsCorrect + root.srsIncorrect;
        let duration = Math.max(0, Math.round((Date.now() - root.sessionStartTime) / 1000));
        backend.finishStudySession(root.sessionId, studied, root.srsCorrect, root.srsIncorrect, duration);
        root.sessionId = -1;
    }
}
