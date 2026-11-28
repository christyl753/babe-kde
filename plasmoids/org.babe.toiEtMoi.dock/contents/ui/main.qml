import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support
import org.kde.taskmanager as TaskManager

PlasmoidItem {
    id: dockRoot

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    Layout.fillWidth: true
    Layout.fillHeight: true
    Layout.minimumWidth: 360
    Layout.minimumHeight: 40

    TaskManager.VirtualDesktopInfo {
        id: vdi
    }

    TaskManager.TasksModel {
        id: tasksModel
        virtualDesktop: vdi.currentDesktop
        filterByVirtualDesktop: true
        filterByScreen: false
        filterByActivity: false
        groupMode: TaskManager.TasksModel.GroupDisabled
    }

    readonly property int currentDesktopNumber: {
        if (!vdi.desktopIds || vdi.desktopIds.length === 0) return 1;
        for (var i = 0; i < vdi.desktopIds.length; i++) {
            if (vdi.desktopIds[i] === vdi.currentDesktop) {
                return i + 1;
            }
        }
        return 1;
    }

    property string browserCmd: "gtk-launch firefox || firefox"
    property string browserMatch: "firefox"
    property string musicCmd: "gtk-launch org.kde.elisa || elisa"
    property string musicMatch: "elisa"

    // Palette dynamique mise à jour en temps réel depuis les photos du fond d'écran
    property color palCardBg: "#221B26"
    property color palPillBg: "#362939"
    property color palPillHover: "#443448"
    property color palBorder: "#4F3D52"
    property color palAccent: "#F2B8CC"

    P5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) {
            var out = (data["stdout"] || "").trim();
            if (source.indexOf("BABE_PALETTE") !== -1) {
                if (out.length > 0) {
                    try {
                        var pal = JSON.parse(out);
                        if (pal.cardBg) dockRoot.palCardBg = pal.cardBg;
                        if (pal.pillBg) dockRoot.palPillBg = pal.pillBg;
                        if (pal.pillHover) dockRoot.palPillHover = pal.pillHover;
                        if (pal.cardBorder) dockRoot.palBorder = pal.cardBorder;
                        if (pal.accent) dockRoot.palAccent = pal.accent;
                    } catch (e) {}
                }
            } else if (source.indexOf("BABE_DOCK_APPS") !== -1) {
                var parts = out.split("|");
                if (parts[0] === "brave-stable") {
                    dockRoot.browserCmd = "gtk-launch brave-browser || gtk-launch com.brave.Browser || brave-browser-stable";
                    dockRoot.browserMatch = "brave";
                } else if (parts[0] === "brave") {
                    dockRoot.browserCmd = "gtk-launch brave-browser || brave-browser";
                    dockRoot.browserMatch = "brave";
                }
                if (parts[1] === "vlc") {
                    dockRoot.musicCmd = "gtk-launch vlc || vlc";
                    dockRoot.musicMatch = "vlc";
                }
            }
            disconnectSource(source);
        }
        function exec(cmd) {
            connectSource(cmd);
        }
    }

    Timer {
        interval: 4500
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: executable.exec("cat \"${XDG_DATA_HOME:-$HOME/.local/share}/babe-kde/theme-palette.json\" 2>/dev/null # BABE_PALETTE")
    }

    Component.onCompleted: {
        executable.exec("sh -c 'b=firefox; [ -f /usr/share/applications/firefox.desktop ] || command -v firefox >/dev/null 2>&1 || { if [ -f /usr/share/applications/brave-browser.desktop ] || [ -L /usr/bin/brave-browser-stable ]; then b=brave-stable; fi; }; m=elisa; [ -f /usr/share/applications/org.kde.elisa.desktop ] || command -v elisa >/dev/null 2>&1 || { command -v vlc >/dev/null 2>&1 && m=vlc; }; printf \"%s|%s\" \"$b\" \"$m\"' # BABE_DOCK_APPS");
    }

    function switchDesktop(num) {
        var total = Math.max(1, vdi.numberOfDesktops);
        var clamped = Math.max(1, Math.min(total, num));
        executable.exec("qdbus-qt6 org.kde.KWin /KWin setCurrentDesktop " + clamped + " || qdbus org.kde.KWin /KWin setCurrentDesktop " + clamped);
    }

    function addDesktop() {
        var pos = Math.max(1, vdi.numberOfDesktops);
        var nextNum = pos + 1;
        var label = nextNum < 10 ? ("0" + nextNum) : String(nextNum);
        executable.exec("qdbus-qt6 org.kde.KWin /VirtualDesktopManager org.kde.KWin.VirtualDesktopManager.createDesktop " + pos + " \"" + label + "\"");
    }

    function closeDesktopByIndex(idx) {
        if (!vdi.desktopIds || vdi.desktopIds.length <= 1 || idx < 0 || idx >= vdi.desktopIds.length) {
            return;
        }
        var targetId = String(vdi.desktopIds[idx]);
        executable.exec("qdbus-qt6 org.kde.KWin /VirtualDesktopManager org.kde.KWin.VirtualDesktopManager.removeDesktop \"" + targetId + "\"");
    }

    function runDetached(cmd) {
        executable.exec("nohup sh -c " + JSON.stringify(cmd) + " >/dev/null 2>&1 &");
    }

    function isPinnedKeyword(appId, appName) {
        var idL = String(appId || "").toLowerCase();
        var nameL = String(appName || "").toLowerCase();
        var keys = [dockRoot.browserMatch, "dolphin", "konsole", dockRoot.musicMatch, "systemsettings"];
        for (var i = 0; i < keys.length; i++) {
            var k = keys[i].toLowerCase();
            if (k.length > 0 && (idL.indexOf(k) !== -1 || nameL.indexOf(k) !== -1)) {
                return true;
            }
        }
        return false;
    }

    function findTaskIndex(keyword) {
        var k = keyword.toLowerCase();
        for (var i = 0; i < tasksModel.count; i++) {
            var idx = tasksModel.index(i, 0);
            var appId = String(tasksModel.data(idx, TaskManager.AbstractTasksModel.AppId) || "").toLowerCase();
            var appName = String(tasksModel.data(idx, TaskManager.AbstractTasksModel.AppName) || "").toLowerCase();
            if (appId.indexOf(k) !== -1 || appName.indexOf(k) !== -1) {
                return i;
            }
        }
        return -1;
    }

    function activateOrLaunch(keyword, cmd) {
        var row = findTaskIndex(keyword);
        if (row >= 0) {
            var idx = tasksModel.index(row, 0);
            var isActive = Boolean(tasksModel.data(idx, TaskManager.AbstractTasksModel.IsActive));
            if (isActive) {
                tasksModel.requestToggleMinimized(idx);
            } else {
                tasksModel.requestActivate(idx);
            }
            return;
        }
        runDetached(cmd);
    }

    function hasUnpinnedOpenWindows() {
        var count = tasksModel.count;
        for (var i = 0; i < count; i++) {
            var idx = tasksModel.index(i, 0);
            var isWin = Boolean(tasksModel.data(idx, TaskManager.AbstractTasksModel.IsWindow));
            if (!isWin) continue;
            var appId = String(tasksModel.data(idx, TaskManager.AbstractTasksModel.AppId) || "");
            var appName = String(tasksModel.data(idx, TaskManager.AbstractTasksModel.AppName) || "");
            if (!isPinnedKeyword(appId, appName)) {
                return true;
            }
        }
        return false;
    }

    function isPinnedTaskActive(keyword) {
        var row = findTaskIndex(keyword);
        if (row < 0) return false;
        var idx = tasksModel.index(row, 0);
        return Boolean(tasksModel.data(idx, TaskManager.AbstractTasksModel.IsActive));
    }

    function dockEssentialApps() {
        return [
            { title: "Navigateur", iconName: "globe", color: "#DDD2D8", match: dockRoot.browserMatch, cmd: dockRoot.browserCmd },
            { title: "Fichiers", iconName: "folder", color: "#E8C187", match: "dolphin", cmd: "dolphin" },
            { title: "Terminal", iconName: "terminal", color: "#A3D9B8", match: "konsole", cmd: "konsole" },
            { title: "Musique", iconName: "music", color: "#F2B8CC", match: dockRoot.musicMatch, cmd: dockRoot.musicCmd },
            { title: "Réglages", iconName: "sliders", color: "#DCD2D8", match: "systemsettings", cmd: "systemsettings" }
        ];
    }

    fullRepresentation: Item {
        anchors.fill: parent

        // =====================================================================
        // GAUCHE : 5 Applications essentielles + TOUTES les applications actives ouvertes
        // =====================================================================
        RowLayout {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 6
            spacing: 5

            Rectangle {
                width: 1
                height: 20
                color: "#362C38"
            }

            Item { width: 2; height: 1 }

            // 5 Applications essentielles épinglées (style vectoriel Maquettes 02 & 03)
            Repeater {
                model: dockRoot.dockEssentialApps()

                Item {
                    width: 36
                    height: 36

                    readonly property bool runningNow: {
                        var _c = tasksModel.count;
                        return dockRoot.findTaskIndex(modelData.match) >= 0;
                    }
                    readonly property bool activeNow: {
                        var _c = tasksModel.count;
                        return dockRoot.isPinnedTaskActive(modelData.match);
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: parent.activeNow ? dockRoot.palPillBg : (appBtnArea.containsMouse ? dockRoot.palPillHover : (parent.runningNow ? dockRoot.palCardBg : "transparent"))
                        border.color: parent.activeNow ? dockRoot.palAccent : (parent.runningNow ? dockRoot.palBorder : "transparent")
                        border.width: 1

                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        VectorIcon {
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            name: modelData.iconName
                            color: modelData.color
                            strokeWidth: 1.75
                        }

                        Rectangle {
                            visible: parent.parent.runningNow
                            width: parent.parent.activeNow ? 14 : 8
                            height: 2
                            radius: 1
                            color: dockRoot.palAccent
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 3
                            anchors.horizontalCenter: parent.horizontalCenter

                            Behavior on width { NumberAnimation { duration: 120 } }
                        }
                    }

                    MouseArea {
                        id: appBtnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: function(mouse) {
                            if (mouse.button === Qt.MiddleButton) {
                                var row = dockRoot.findTaskIndex(modelData.match);
                                if (row >= 0) {
                                    tasksModel.requestClose(tasksModel.index(row, 0));
                                }
                            } else {
                                dockRoot.activateOrLaunch(modelData.match, modelData.cmd);
                            }
                        }
                    }

                    QQC2.ToolTip.visible: appBtnArea.containsMouse
                    QQC2.ToolTip.text: modelData.title
                    QQC2.ToolTip.delay: 400
                }
            }

            // Séparateur discret affiché uniquement quand d'autres fenêtres NON épinglées sont ouvertes
            Rectangle {
                visible: {
                    var _c = tasksModel.count;
                    return dockRoot.hasUnpinnedOpenWindows();
                }
                width: 1
                height: 18
                color: "#362C38"
                Layout.leftMargin: 4
                Layout.rightMargin: 4
            }

            // Uniquement les fenêtres actives NON déjà épinglées à gauche (évite toute duplication)
            Repeater {
                id: activeAppsRepeater
                model: tasksModel

                Item {
                    readonly property bool isExtraWindow: Boolean(model.IsWindow) && !dockRoot.isPinnedKeyword(model.AppId, model.AppName)
                    visible: isExtraWindow
                    Layout.preferredWidth: isExtraWindow ? 36 : 0
                    Layout.preferredHeight: 36
                    width: isExtraWindow ? 36 : 0
                    height: 36

                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: model.IsActive ? dockRoot.palPillBg : (taskHover.containsMouse ? dockRoot.palPillHover : dockRoot.palCardBg)
                        border.color: model.IsActive ? dockRoot.palAccent : dockRoot.palBorder
                        border.width: 1
                        opacity: model.IsMinimized ? 0.52 : 1.0

                        Behavior on color { ColorAnimation { duration: 220 } }
                        Behavior on border.color { ColorAnimation { duration: 220 } }

                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: 19
                            height: 19
                            source: model.decoration
                        }

                        Rectangle {
                            width: model.IsActive ? 14 : 6
                            height: 2
                            radius: 1
                            color: model.IsActive ? dockRoot.palAccent : "#A898A1"
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 3
                            anchors.horizontalCenter: parent.horizontalCenter

                            Behavior on width { NumberAnimation { duration: 120 } }
                        }
                    }

                    MouseArea {
                        id: taskHover
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: function(mouse) {
                            var idx = tasksModel.index(index, 0);
                            if (mouse.button === Qt.MiddleButton) {
                                tasksModel.requestClose(idx);
                            } else if (model.IsActive) {
                                tasksModel.requestToggleMinimized(idx);
                            } else {
                                tasksModel.requestActivate(idx);
                            }
                        }
                    }

                    QQC2.ToolTip.visible: taskHover.containsMouse
                    QQC2.ToolTip.text: model.display || model.AppName || ""
                    QQC2.ToolTip.delay: 350
                }
            }
        }

        // =====================================================================
        // CENTRE : Bureaux virtuels façon onglets (dynamiques + bouton × fermer + bouton +)
        // =====================================================================
        Row {
            anchors.centerIn: parent
            spacing: 6

            Repeater {
                model: Math.max(1, vdi.numberOfDesktops)

                Rectangle {
                    id: deskPill
                    readonly property int desktopNum: index + 1
                    readonly property bool isActive: dockRoot.currentDesktopNumber === desktopNum
                    readonly property string desktopNumStr: desktopNum < 10 ? ("0" + desktopNum) : String(desktopNum)
                    readonly property string customName: (vdi.desktopNames && index < vdi.desktopNames.length) ? String(vdi.desktopNames[index] || "") : ""
                    readonly property bool showLabel: isActive && (desktopNum === 1 || (customName.length > 0 && customName !== desktopNumStr && customName !== String(desktopNum)))
                    readonly property bool canClose: vdi.numberOfDesktops > 1 && (deskHover.hovered || closeBtnArea.containsMouse)

                    anchors.verticalCenter: parent.verticalCenter
                    height: 34
                    width: pillContent.implicitWidth + 24
                    radius: 10
                    color: isActive ? dockRoot.palPillBg : (deskHover.hovered ? dockRoot.palCardBg : "transparent")
                    border.color: isActive ? dockRoot.palBorder : (deskHover.hovered ? dockRoot.palBorder : "transparent")
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 220 } }
                    Behavior on border.color { ColorAnimation { duration: 220 } }

                    HoverHandler {
                        id: deskHover
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dockRoot.switchDesktop(deskPill.desktopNum)
                        onWheel: function(wheel) {
                            dockRoot.switchDesktop(wheel.angleDelta.y < 0 ? dockRoot.currentDesktopNumber + 1 : dockRoot.currentDesktopNumber - 1);
                        }
                    }

                    Row {
                        id: pillContent
                        anchors.centerIn: parent
                        spacing: 8

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: deskPill.desktopNumStr
                            font.family: "Inter"
                            font.pixelSize: 11
                            font.weight: deskPill.isActive ? Font.Medium : Font.Normal
                            color: deskPill.isActive ? (deskPill.showLabel ? "#C4B2BD" : "#FAF5F7") : "#A898A1"
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: deskPill.showLabel
                            text: deskPill.desktopNum === 1
                                ? (Plasmoid.configuration.primaryDesktopLabel || "Notre espace")
                                : deskPill.customName
                            font.family: "Inter"
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: "#FAF5F7"
                        }

                        // Bouton × façon onglet pour fermer directement ce bureau virtuel
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: deskPill.canClose
                            width: 16
                            height: 16
                            radius: 8
                            color: closeBtnArea.containsMouse ? "#5A3D4D" : "#2A202D"

                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                font.family: "Inter"
                                font.pixelSize: 12
                                color: closeBtnArea.containsMouse ? "#F2B8CC" : "#C9B6C1"
                            }

                            MouseArea {
                                id: closeBtnArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dockRoot.closeDesktopByIndex(index)
                            }
                        }
                    }
                }
            }

            // Bouton discret "+" pour ajouter un nouveau bureau façon onglet
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 28
                height: 28
                radius: 9
                color: addDeskArea.containsMouse ? "#2F2534" : "transparent"
                border.color: addDeskArea.containsMouse ? "#4A3A4F" : "transparent"
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "+"
                    font.family: "Inter"
                    font.pixelSize: 15
                    color: addDeskArea.containsMouse ? "#F2B8CC" : "#8E7F88"
                }

                MouseArea {
                    id: addDeskArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: dockRoot.addDesktop()
                }

                QQC2.ToolTip.visible: addDeskArea.containsMouse
                QQC2.ToolTip.text: "Nouveau bureau"
                QQC2.ToolTip.delay: 400
            }
        }
    }
}
