import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components" // Важно для доступа к StatsDialog

Rectangle {
    id: root
    color: "#F4F6F8"

    signal goBackToModules()

    // Состояние игры
    property var allCards: []
    property var rounds: []
    property int currentRoundIndex: 0
    
    property int errorsCount: 0
    property int totalMatched: 0
    property int currentRoundTotal: 0
    property int currentRoundMatches: 0
    
    // Выбор
    property int selectedTermId: -1
    property int selectedTransId: -1

    ListModel { id: termsModel }
    ListModel { id: transModel }

    Component.onCompleted: setupGame()
    
    Connections {
        target: backend
        function onDataChanged() { setupGame() }
    }

    function setupGame() {
        if (!backend.moduleCards || backend.moduleCards.length === 0) return;

        // Перемешиваем весь пул
        allCards = backend.moduleCards.slice();
        for (let i = allCards.length - 1; i > 0; i--) {
            const j = Math.floor(Math.random() * (i + 1));
            [allCards[i], allCards[j]] = [allCards[j], allCards[i]];
        }

        // Нарезаем на раунды по 6 слов
        rounds = [];
        let temp = allCards.slice();
        while (temp.length > 0) {
            rounds.push(temp.splice(0, 6));
        }

        currentRoundIndex = 0;
        errorsCount = 0;
        totalMatched = 0;
        
        startRound();
    }

    function startRound() {
        if (currentRoundIndex >= rounds.length) {
            showStats();
            return;
        }

        let currentRoundCards = rounds[currentRoundIndex];
        currentRoundTotal = currentRoundCards.length;
        currentRoundMatches = 0;
        selectedTermId = -1;
        selectedTransId = -1;
        nextRoundBtn.visible = false;

        // Перемешиваем внутри раунда
        let terms = currentRoundCards.slice().sort(() => Math.random() - 0.5);
        let trans = currentRoundCards.slice().sort(() => Math.random() - 0.5);

        termsModel.clear();
        for (let t of terms) {
            termsModel.append({ "id": t.id, "text": t.term, "matched": false });
        }

        transModel.clear();
        for (let tr of trans) {
            transModel.append({ "id": tr.id, "text": tr.translation, "matched": false });
        }
    }

    function findIndex(model, id) {
        for (let i = 0; i < model.count; i++) {
            if (model.get(i).id === id) return i;
        }
        return -1;
    }

    function checkMatch() {
        if (selectedTermId !== -1 && selectedTransId !== -1) {
            if (selectedTermId === selectedTransId) {
                correctTimer.start(); // Запуск зеленой подсветки
            } else {
                errorsCount++;
                errorTimer.start(); // Запуск красной подсветки
            }
        }
    }

    Timer {
        id: errorTimer
        interval: 500
        onTriggered: {
            selectedTermId = -1;
            selectedTransId = -1;
        }
    }

    Timer {
        id: correctTimer
        interval: 400
        onTriggered: {
            let tIdx = findIndex(termsModel, selectedTermId);
            let trIdx = findIndex(transModel, selectedTransId);
            
            if (tIdx !== -1 && trIdx !== -1) {
                termsModel.setProperty(tIdx, "matched", true);
                transModel.setProperty(trIdx, "matched", true);
            }

            totalMatched++;
            currentRoundMatches++;
            selectedTermId = -1;
            selectedTransId = -1;

            if (currentRoundMatches === currentRoundTotal) {
                if (currentRoundIndex < rounds.length - 1) {
                    nextRoundBtn.visible = true; 
                } else {
                    showStats(); 
                }
            }
        }
    }

    function showStats() {
        statsDialog.totalText = allCards.length.toString();
        statsDialog.correctText = totalMatched.toString();
        statsDialog.incorrectText = errorsCount.toString();
        let totalTries = totalMatched + errorsCount;
        let percent = totalTries === 0 ? 0 : Math.round((totalMatched / totalTries) * 100);
        statsDialog.percentText = percent + "%";
        statsDialog.open();
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 40
        spacing: 20

        // Шапка
        RowLayout {
            Layout.fillWidth: true
            Text {
                text: "Сопоставление: " + backend.currentModuleName
                font.pixelSize: 28; font.bold: true; color: "#2E3856"
                Layout.fillWidth: true
            }
            Text {
                text: "Раунд " + (currentRoundIndex + 1) + " из " + rounds.length
                font.pixelSize: 20; font.bold: true; color: "#718096"
                Layout.rightMargin: 20
            }
            Button {
                text: "Прервать"
                padding: 10
                background: Rectangle { color: "#E2E8F0"; radius: 8 }
                contentItem: Text { text: parent.text; color: "#D32F2F"; font.bold: true; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                onClicked: root.showStats()
            }
        }

        // Игровое поле (Два столбца)
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 40

            // Левый столбец
            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10
                model: termsModel
                interactive: false

                delegate: Rectangle {
                    width: ListView.view.width
                    height: 60
                    radius: 8
                    
                    property bool isSelected: root.selectedTermId === model.id
                    property bool isError: isSelected && root.selectedTransId !== -1 && root.selectedTermId !== root.selectedTransId
                    property bool isCorrect: isSelected && root.selectedTransId !== -1 && root.selectedTermId === root.selectedTransId

                    opacity: model.matched ? 0 : 1
                    visible: !model.matched
                    Behavior on opacity { NumberAnimation { duration: 300 } }

                    color: {
                        if (isError) return "#FFCDD2"; // Красный
                        if (isCorrect) return "#E2F0D9"; // Зеленый
                        if (isSelected) return "#E3F2FD"; // Синий
                        return "#FFFFFF";
                    }
                    border.color: {
                        if (isError) return "#D32F2F";
                        if (isCorrect) return "#2E7D32";
                        if (isSelected) return "#4255FF";
                        return "#E2E8F0";
                    }
                    border.width: (isSelected || isError || isCorrect) ? 2 : 1

                    Text {
                        anchors.centerIn: parent
                        text: model.text
                        font.pixelSize: 18; font.bold: true; color: "#2E3856"
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !model.matched && (root.selectedTermId === -1 || isSelected)
                        onClicked: {
                            root.selectedTermId = model.id;
                            root.checkMatch();
                        }
                    }
                }
            }

            // Правый столбец
            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10
                model: transModel
                interactive: false

                delegate: Rectangle {
                    width: ListView.view.width
                    height: 60
                    radius: 8
                    
                    property bool isSelected: root.selectedTransId === model.id
                    property bool isError: isSelected && root.selectedTermId !== -1 && root.selectedTransId !== root.selectedTermId
                    property bool isCorrect: isSelected && root.selectedTermId !== -1 && root.selectedTermId === root.selectedTransId

                    opacity: model.matched ? 0 : 1
                    visible: !model.matched
                    Behavior on opacity { NumberAnimation { duration: 300 } }

                    color: {
                        if (isError) return "#FFCDD2"; // Красный
                        if (isCorrect) return "#E2F0D9"; // Зеленый
                        if (isSelected) return "#E3F2FD"; // Синий
                        return "#FFFFFF";
                    }
                    border.color: {
                        if (isError) return "#D32F2F";
                        if (isCorrect) return "#2E7D32";
                        if (isSelected) return "#4255FF";
                        return "#E2E8F0";
                    }
                    border.width: (isSelected || isError || isCorrect) ? 2 : 1

                    Text {
                        anchors.centerIn: parent
                        text: model.text
                        font.pixelSize: 18; color: "#2E3856"
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !model.matched && (root.selectedTransId === -1 || isSelected)
                        onClicked: {
                            root.selectedTransId = model.id;
                            root.checkMatch();
                        }
                    }
                }
            }
        }
        
        // Кнопка следующего раунда
        Button {
            id: nextRoundBtn
            visible: false
            text: "Следующий раунд"
            Layout.alignment: Qt.AlignHCenter
            padding: 15
            background: Rectangle { color: "#3EB489"; radius: 8 }
            contentItem: Text { text: parent.text; color: "white"; font.bold: true; font.pixelSize: 18 }
            onClicked: {
                currentRoundIndex++;
                startRound();
            }
        }
    }

    StatsDialog {
        id: statsDialog
        headerTitle: "Результаты сопоставления"
        totalLabel: "Всего слов: "
        correctLabel: "Найдено пар: "
        incorrectLabel: "Ошибок: "
        percentLabel: "Точность: "
        onGoBackRequested: root.goBackToModules()
    }
}
