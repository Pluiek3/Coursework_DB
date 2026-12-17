import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "components"
import "views"

ApplicationWindow {
    visible: true
    width: 1100
    height: 700
    title: "Slovníček"

    StackLayout {
        anchors.fill: parent
        currentIndex: backend.isLoggedIn ? 1 : 0

        LoginView {}

        RowLayout {
            spacing: 0

            Sidebar {
                Layout.preferredWidth: 260
                Layout.fillHeight: true

                onViewRequested: (viewName) => {
                    if (viewName === "home") mainStack.replace(homeViewComp)
                    else if (viewName === "profile") mainStack.replace(profileViewComp)
                    else if (viewName === "dictionary") mainStack.replace(dictionaryViewComp)
                    else if (viewName === "module") mainStack.replace(moduleViewComp)
                    else if (viewName === "reports") mainStack.replace(reportsViewComp)
                    else if (viewName === "backup") mainStack.replace(backupViewComp)
                }
            }

            StackView {
                id: mainStack
                Layout.fillWidth: true
                Layout.fillHeight: true
                initialItem: homeViewComp
                clip: true

                replaceEnter: Transition {
                    NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 250 }
                }
                replaceExit: Transition {
                    NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 250 }
                }
            }
        }
    }

    Component { id: homeViewComp; HomeView {} }
    Component { id: profileViewComp; ProfileView {} }

    Component {
        id: dictionaryViewComp
        DictionaryView {
            onModuleClicked: (moduleId, moduleName) => {
                backend.selectModule(moduleId, moduleName)
                mainStack.replace(moduleViewComp)
            }
            onExerciseRequested: (mode) => {
                if (mode === "direct") mainStack.replace(exerciseDirectComp)
                else if (mode === "back") mainStack.replace(exerciseBackComp)
                else if (mode === "match") mainStack.replace(matchingViewComp)
            }
            onDictionaryDeleted: mainStack.replace(homeViewComp)
        }
    }

    Component {
        id: moduleViewComp
        ModuleView {
            onExerciseRequested: (mode) => {
                if (mode === "direct") mainStack.replace(exerciseDirectComp)
                else if (mode === "back") mainStack.replace(exerciseBackComp)
                else if (mode === "match") mainStack.replace(matchingViewComp)
            }
            onModuleDeleted: mainStack.replace(dictionaryViewComp)
        }
    }

    Component {
        id: exerciseDirectComp
        ExerciseView { mode: "direct"; onGoBackToModules: mainStack.replace(moduleViewComp) }
    }
    Component {
        id: exerciseBackComp
        ExerciseView { mode: "back"; onGoBackToModules: mainStack.replace(moduleViewComp) }
    }
    Component {
        id: matchingViewComp
        MatchingView { onGoBackToModules: mainStack.replace(moduleViewComp) }
    }
    
    Component { id: reportsViewComp; ReportsView {} }
    
    Component { id: backupViewComp; BackupView {} }
}
