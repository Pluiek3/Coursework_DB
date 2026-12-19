import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    color: "#F4F6F8"

    property string reportKey: "errors_by_modules"
    property var params: ({
        "limit": 10,
        "min_cards": 1,
        "date_from": "",
        "date_to": "",
        "min_sessions": 1
    })

    property var reportsList: [
        { key: "errors_by_modules", title: "Ошибки по модулям" },
        { key: "dictionaries_stats", title: "Статистика по словарям" },
        { key: "activity_by_days", title: "Активность по дням" },
        { key: "srs_buckets", title: "Распределение SRS по интервалам" },
        { key: "problem_words", title: "Топ проблемных слов" }
    ]

    function currentReportFields() {
        switch (reportKey) {
            case "errors_by_modules": return ["limit"]
            case "dictionaries_stats": return ["min_cards"]
            case "activity_by_days": return ["date_from", "date_to", "min_sessions"]
            case "srs_buckets": return ["min_cards"]
            case "problem_words": return ["limit"]
        }
        return []
    }

    function hasField(f) {
        return currentReportFields().indexOf(f) >= 0
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 40
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: "Отчёты"
                font.pixelSize: 32; font.bold: true; color: "#2E3856"
                Layout.fillWidth: true
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            ComboBox {
                id: reportCombo
                Layout.preferredWidth: 520
                Layout.minimumWidth: 420
                Layout.fillWidth: true
                Layout.preferredHeight: 40
                Layout.alignment: Qt.AlignVCenter

                model: root.reportsList
                textRole: "title"
                currentIndex: 0
                font.pixelSize: 14

                popup.width: Math.max(width, 420)

                onActivated: (index) => {
                    root.reportKey = root.reportsList[index].key
                }
            }

            TextField {
                id: limitField
                visible: root.hasField("limit")
                Layout.preferredWidth: 120
                Layout.preferredHeight: 40
                Layout.alignment: Qt.AlignVCenter
                placeholderText: "Лимит"
                text: "10"
                padding: 10
                background: Rectangle { color: "#FFFFFF"; radius: 8; border.color: "#E2E8F0" }
            }

            TextField {
                id: minCardsField
                visible: root.hasField("min_cards")
                Layout.preferredWidth: 160
                Layout.preferredHeight: 40
                Layout.alignment: Qt.AlignVCenter
                placeholderText: "Мин. карточек"
                text: "1"
                padding: 10
                background: Rectangle { color: "#FFFFFF"; radius: 8; border.color: "#E2E8F0" }
            }

            TextField {
                id: dateFromField
                visible: root.hasField("date_from")
                Layout.preferredWidth: 150
                Layout.preferredHeight: 40
                Layout.alignment: Qt.AlignVCenter
                placeholderText: "С (YYYY-MM-DD)"
                padding: 10
                background: Rectangle { color: "#FFFFFF"; radius: 8; border.color: "#E2E8F0" }
            }

            TextField {
                id: dateToField
                visible: root.hasField("date_to")
                Layout.preferredWidth: 150
                Layout.preferredHeight: 40
                Layout.alignment: Qt.AlignVCenter
                placeholderText: "По (YYYY-MM-DD)"
                padding: 10
                background: Rectangle { color: "#FFFFFF"; radius: 8; border.color: "#E2E8F0" }
            }

            TextField {
                id: minSessionsField
                visible: root.hasField("min_sessions")
                Layout.preferredWidth: 160
                Layout.preferredHeight: 40
                Layout.alignment: Qt.AlignVCenter
                placeholderText: "Мин. сессий"
                text: "1"
                padding: 10
                background: Rectangle { color: "#FFFFFF"; radius: 8; border.color: "#E2E8F0" }
            }

            Button {
                text: "Сформировать"
                Layout.preferredHeight: 40
                Layout.alignment: Qt.AlignVCenter
                padding: 12
                background: Rectangle { color: "#4255FF"; radius: 8 }
                contentItem: Text {
                    text: parent.text; color: "white"; font.bold: true; font.pixelSize: 14
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                }
                onClicked: {
                    let p = {}
                    if (root.hasField("limit")) p.limit = parseInt(limitField.text || "10")
                    if (root.hasField("min_cards")) p.min_cards = parseInt(minCardsField.text || "1")
                    if (root.hasField("date_from")) p.date_from = dateFromField.text.trim()
                    if (root.hasField("date_to")) p.date_to = dateToField.text.trim()
                    if (root.hasField("min_sessions")) p.min_sessions = parseInt(minSessionsField.text || "1")
                    backend.generateReport(root.reportKey, JSON.stringify(p))
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Text {
                text: backend.reportTitle !== "" ? backend.reportTitle : ""
                font.pixelSize: 18; font.bold: true; color: "#2E3856"
                Layout.fillWidth: true
            }

            Button {
                text: "CSV"; padding: 8
                background: Rectangle { color: "#3EB489"; radius: 8 }
                contentItem: Text { text: parent.text; color: "white"; font.bold: true }
                onClicked: backend.exportReport("csv")
            }
            Button {
                text: "JSON"; padding: 8
                background: Rectangle { color: "#3EB489"; radius: 8 }
                contentItem: Text { text: parent.text; color: "white"; font.bold: true }
                onClicked: backend.exportReport("json")
            }
            Button {
                text: "XLSX"; padding: 8
                background: Rectangle { color: "#3EB489"; radius: 8 }
                contentItem: Text { text: parent.text; color: "white"; font.bold: true }
                onClicked: backend.exportReport("xlsx")
            }
            Button {
                text: "PDF"; padding: 8
                background: Rectangle { color: "#3EB489"; radius: 8 }
                contentItem: Text { text: parent.text; color: "white"; font.bold: true }
                onClicked: backend.exportReport("pdf")
            }
            Button {
                text: "Обновить агрегаты"
                padding: 8
                background: Rectangle { color: "#E2E8F0"; radius: 8 }
                contentItem: Text {
                    text: parent.text; color: "#2E3856"; font.bold: true
                }
                onClicked: backend.refreshReportsMV()
            }
        }

        Text {
            text: backend.reportMessage
            font.pixelSize: 13; color: "#718096"
            visible: backend.reportMessage !== ""
        }

        Text {
            text: backend.lastError
            font.pixelSize: 13; color: "#D32F2F"
            visible: backend.lastError !== ""
        }

        ListView {
            id: reportList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 4
            model: backend.reportRows

            header: Rectangle {
                width: reportList.width
                height: 36
                color: "#E2E8F0"
                radius: 6

                Row {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 10

                    Repeater {
                        model: backend.reportColumns
                        Text {
                            text: modelData
                            font.bold: true; font.pixelSize: 13; color: "#2E3856"
                            width: (reportList.width - 20) / Math.max(1, backend.reportColumns.length)
                            elide: Text.ElideRight
                        }
                    }
                }
            }

            delegate: Rectangle {
                width: reportList.width
                height: 34
                color: "#FFFFFF"
                border.color: "#E2E8F0"
                radius: 6

                Row {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 10

                    Repeater {
                        model: modelData
                        Text {
                            text: modelData
                            font.pixelSize: 13; color: "#2E3856"
                            width: (reportList.width - 20) / Math.max(1, backend.reportColumns.length)
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}
