import QtQuick
import QtQuick.Layouts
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
    Layout.minimumWidth: 480
    Layout.minimumHeight: 40

    TaskManager.VirtualDesktopInfo {
        id: vdi
    }

    TaskManager.TasksModel {
        id: tasksModel
        virtualDesktop: vdi.currentDesktop
        filterByVirtualDesktop: true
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

    property string browserCmd: "firefox"
    property string browserMatch: "firefox"
    property string musicCmd: "elisa"
    property string musicMatch: "elisa"

    property bool audioMuted: false
    property int batteryPercent: -1
    property string time24Text: "21:08"
    property string shortDateText: "27/11/2026"

    P5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) {
            var out = (data["stdout"] || "").trim();
            if (source.indexOf("BABE_DOCK_APPS") !== -1) {
                var parts = out.split("|");
                if (parts[0] === "brave-stable") {
                    dockRoot.browserCmd = "brave-browser-stable";
                    dockRoot.browserMatch = "brave";
                } else if (parts[0] === "brave") {
                    dockRoot.browserCmd = "brave-browser";
                    dockRoot.browserMatch = "brave";
                }
                if (parts[1] === "vlc") {
                    dockRoot.musicCmd = "vlc";
                    dockRoot.musicMatch = "vlc";
                }
            } else if (source.indexOf("BABE_DOCK_SYS") !== -1) {
                var lines = out.split("\n");
                dockRoot.audioMuted = ((lines[0] || "").indexOf("MUTED") !== -1);
                var bat = parseInt(lines[1] || "-1", 10);
                dockRoot.batteryPercent = isNaN(bat) ? -1 : bat;
            }
            disconnectSource(source);
        }
        function exec(cmd) {
            connectSource(cmd);
        }
    }

    function updateDockClock() {
        var now = new Date();
        var hh = String(now.getHours()).padStart(2, "0");
        var mm = String(now.getMinutes()).padStart(2, "0");
        var dd = String(now.getDate()).padStart(2, "0");
        var mo = String(now.getMonth() + 1).padStart(2, "0");
        var yyyy = String(now.getFullYear());
        dockRoot.time24Text = hh + ":" + mm;
        dockRoot.shortDateText = dd + "/" + mo + "/" + yyyy;
    }

    function pollSystemStatus() {
        executable.exec("sh -c 'wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null || echo OK; cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -n1 || echo -1' # BABE_DOCK_SYS");
    }

    Component.onCompleted: {
        executable.exec("sh -c 'b=firefox; [ -f /usr/share/applications/firefox.desktop ] || command -v firefox >/dev/null 2>&1 || { if [ -f /usr/share/applications/brave-browser.desktop ] || [ -L /usr/bin/brave-browser-stable ]; then b=brave-stable; fi; }; m=elisa; [ -f /usr/share/applications/org.kde.elisa.desktop ] || command -v elisa >/dev/null 2>&1 || { command -v vlc >/dev/null 2>&1 && m=vlc; }; printf \"%s|%s\" \"$b\" \"$m\"' # BABE_DOCK_APPS");
        updateDockClock();
        pollSystemStatus();
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        onTriggered: {
            dockRoot.updateDockClock();
            dockRoot.pollSystemStatus();
        }
    }

    function switchDesktop(num) {
        executable.exec("qdbus-qt6 org.kde.KWin /KWin setCurrentDesktop " + num + " || qdbus org.kde.KWin /KWin setCurrentDesktop " + num);
    }

    function runDetached(cmd) {
        executable.exec("nohup sh -c " + JSON.stringify(cmd) + " >/dev/null 2>&1 &");
    }

    function isAppOpen(keyword) {
        var k = keyword.toLowerCase();
        for (var i = 0; i < tasksModel.count; i++) {
            var idx = tasksModel.index(i, 0);
            var appId = String(tasksModel.data(idx, TaskManager.AbstractTasksModel.AppId) || "").toLowerCase();
            var appName = String(tasksModel.data(idx, TaskManager.AbstractTasksModel.AppName) || "").toLowerCase();
            if (appId.indexOf(k) !== -1 || appName.indexOf(k) !== -1) {
                return true;
            }
        }
        return false;
    }

    function activateOrLaunch(keyword, cmd) {
        var k = keyword.toLowerCase();
        for (var i = 0; i < tasksModel.count; i++) {
            var idx = tasksModel.index(i, 0);
            var appId = String(tasksModel.data(idx, TaskManager.AbstractTasksModel.AppId) || "").toLowerCase();
            var appName = String(tasksModel.data(idx, TaskManager.AbstractTasksModel.AppName) || "").toLowerCase();
            if (appId.indexOf(k) !== -1 || appName.indexOf(k) !== -1) {
                tasksModel.requestActivate(idx);
                return;
            }
        }
        runDetached(cmd);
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
        // GAUCHE : Séparateur fin + 5 Applications essentielles + Fenêtres actives
        // =====================================================================
        RowLayout {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 6
            spacing: 6

            Rectangle {
                width: 1
                height: 20
                color: "#362C38"
            }

            Item { width: 2; height: 1 }

            Repeater {
                model: dockRoot.dockEssentialApps()

                Item {
                    width: 36
                    height: 36

                    readonly property bool runningNow: {
                        // Force réévaluation quand tasksModel.count change
                        var _c = tasksModel.count;
                        return dockRoot.isAppOpen(modelData.match);
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: appBtnArea.containsMouse ? "#2F2633" : (parent.runningNow ? "#28202B" : "transparent")
                        border.color: parent.runningNow ? "#3E3142" : "transparent"
                        border.width: 1

                        Behavior on color { ColorAnimation { duration: 120 } }

                        VectorIcon {
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            name: modelData.iconName
                            color: modelData.color
                            strokeWidth: 1.75
                        }

                        // Trait rose actif sous l'application ouverte (exactement comme Dolphin sur Maquettes 02 & 03)
                        Rectangle {
                            visible: parent.parent.runningNow
                            width: 10
                            height: 2
                            radius: 1
                            color: "#F2B8CC"
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 3
                            anchors.horizontalCenter: parent.horizontalCenter
                        }
                    }

                    MouseArea {
                        id: appBtnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dockRoot.activateOrLaunch(modelData.match, modelData.cmd)
                    }
                }
            }
        }

        // =====================================================================
        // CENTRE EXACT : Pilule des bureaux virtuels [ 01  Notre espace ]  02
        // =====================================================================
        RowLayout {
            anchors.centerIn: parent
            spacing: 6

            // Bureau 01 : "01  Notre espace"
            Rectangle {
                height: 34
                width: d1Row.implicitWidth + 28
                radius: 10
                color: dockRoot.currentDesktopNumber === 1 ? "#362939" : (d1Hover.containsMouse ? "#261F29" : "transparent")
                border.color: dockRoot.currentDesktopNumber === 1 ? "#4F3D52" : "transparent"
                border.width: 1

                Behavior on color { ColorAnimation { duration: 130 } }

                RowLayout {
                    id: d1Row
                    anchors.centerIn: parent
                    spacing: 10

                    Text {
                        text: "01"
                        font.family: "Inter"
                        font.pixelSize: 11
                        color: dockRoot.currentDesktopNumber === 1 ? "#C4B2BD" : "#8E7F88"
                    }

                    Text {
                        text: Plasmoid.configuration.primaryDesktopLabel || "Notre espace"
                        font.family: "Inter"
                        font.pixelSize: 12
                        font.weight: dockRoot.currentDesktopNumber === 1 ? Font.Medium : Font.Normal
                        color: dockRoot.currentDesktopNumber === 1 ? "#FAF5F7" : "#A898A1"
                    }
                }

                MouseArea {
                    id: d1Hover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: dockRoot.switchDesktop(1)
                    onWheel: function(wheel) {
                        dockRoot.switchDesktop(wheel.angleDelta.y < 0 ? 2 : 1);
                    }
                }
            }

            // Bureau 02 : "02" (espace libre pour les fenêtres et fichiers)
            Rectangle {
                height: 34
                width: 38
                radius: 10
                color: dockRoot.currentDesktopNumber >= 2 ? "#362939" : (d2Hover.containsMouse ? "#261F29" : "transparent")
                border.color: dockRoot.currentDesktopNumber >= 2 ? "#4F3D52" : "transparent"
                border.width: 1

                Behavior on color { ColorAnimation { duration: 130 } }

                Text {
                    anchors.centerIn: parent
                    text: "02"
                    font.family: "Inter"
                    font.pixelSize: 12
                    font.weight: dockRoot.currentDesktopNumber >= 2 ? Font.Medium : Font.Normal
                    color: dockRoot.currentDesktopNumber >= 2 ? "#FAF5F7" : "#A898A1"
                }

                MouseArea {
                    id: d2Hover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: dockRoot.switchDesktop(2)
                    onWheel: function(wheel) {
                        dockRoot.switchDesktop(wheel.angleDelta.y < 0 ? 2 : 1);
                    }
                }
            }
        }

        // =====================================================================
        // DROITE : Cloche, Chevron, Réseau, Volume, Batterie, Horloge 24h, Bureau
        // =====================================================================
        RowLayout {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.rightMargin: 8
            spacing: 12

            // Notifications
            Item {
                width: 24; height: 24
                VectorIcon {
                    anchors.centerIn: parent
                    width: 16; height: 16
                    name: "bell"
                    color: bellHover.containsMouse ? "#F2B8CC" : "#E6DCE1"
                }
                MouseArea {
                    id: bellHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: dockRoot.runDetached("kcmshell6 kcm_notifications || systemsettings")
                }
            }

            // Chevron système
            Item {
                width: 20; height: 24
                VectorIcon {
                    anchors.centerIn: parent
                    width: 13; height: 13
                    name: "chevron-up"
                    color: trayHover.containsMouse ? "#FAF5F7" : "#B5A4AE"
                }
                MouseArea {
                    id: trayHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: dockRoot.runDetached("systemsettings")
                }
            }

            Rectangle {
                width: 1
                height: 18
                color: "#362C38"
            }

            // Réseau / Wi-Fi
            Item {
                width: 24; height: 24
                VectorIcon {
                    anchors.centerIn: parent
                    width: 16; height: 16
                    name: "wifi"
                    color: netHover.containsMouse ? "#F2B8CC" : "#E6DCE1"
                }
                MouseArea {
                    id: netHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: dockRoot.runDetached("kcmshell6 kcm_networkmanagement || nm-connection-editor")
                }
            }

            // Volume PipeWire (clic = muet, molette = +/- 5%, clic droit = mixeur)
            Item {
                width: 24; height: 24
                VectorIcon {
                    anchors.centerIn: parent
                    width: 16; height: 16
                    name: dockRoot.audioMuted ? "volume-muted" : "volume"
                    color: dockRoot.audioMuted ? "#F2B8CC" : (volHover.containsMouse ? "#F2B8CC" : "#E6DCE1")
                }
                MouseArea {
                    id: volHover
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: function(mouse) {
                        if (mouse.button === Qt.RightButton) {
                            dockRoot.runDetached("pavucontrol-qt || kcmshell6 kcm_pulseaudio");
                        } else {
                            executable.exec("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle");
                            dockRoot.audioMuted = !dockRoot.audioMuted;
                        }
                    }
                    onWheel: function(wheel) {
                        if (wheel.angleDelta.y > 0) {
                            executable.exec("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+");
                        } else if (wheel.angleDelta.y < 0) {
                            executable.exec("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-");
                        }
                    }
                }
            }

            // Batterie réelle (affichée automatiquement sur PC portable)
            RowLayout {
                visible: dockRoot.batteryPercent >= 0
                spacing: 5

                VectorIcon {
                    width: 18; height: 18
                    name: "battery"
                    color: "#E6DCE1"
                }

                Text {
                    text: dockRoot.batteryPercent + " %"
                    font.family: "Inter"
                    font.pixelSize: 12
                    color: "#E6DCE1"
                }
            }

            // Horloge 24h & Date française JJ/MM/AAAA
            Item {
                width: clockCol.implicitWidth
                height: 34

                ColumnLayout {
                    id: clockCol
                    anchors.centerIn: parent
                    spacing: 1

                    Text {
                        Layout.alignment: Qt.AlignRight
                        text: dockRoot.time24Text
                        font.family: "Inter"
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        color: "#FAF5F7"
                    }

                    Text {
                        Layout.alignment: Qt.AlignRight
                        text: dockRoot.shortDateText
                        font.family: "Inter"
                        font.pixelSize: 10
                        color: "#A898A1"
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: dockRoot.runDetached("kcmshell6 kcm_clock")
                }
            }

            // Bouton Afficher le bureau (icône moniteur fine à droite, Maquettes 02 & 03)
            Item {
                width: 26; height: 26
                VectorIcon {
                    anchors.centerIn: parent
                    width: 16; height: 16
                    name: "monitor"
                    color: deskHover.containsMouse ? "#F2B8CC" : "#C9B8C2"
                }
                MouseArea {
                    id: deskHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: executable.exec("qdbus-qt6 org.kde.kglobalaccel /component/kwin invokeShortcut 'Show Desktop' || qdbus org.kde.kglobalaccel /component/kwin invokeShortcut 'Show Desktop'")
                }
            }
        }
    }
}
