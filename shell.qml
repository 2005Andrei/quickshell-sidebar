import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import "sidebarRight"
import "countdown"

ShellRoot {
    PanelWindow {
        id: countdown
        color: "transparent"
        implicitWidth: 210
        implicitHeight: 200 
        property bool countdownVisible: false
        visible: countdownVisible || countdownAnimation.running

        anchors {
            top: true
            left: true
        }

        
        IpcHandler {
            target: "countdown"
            function toggle(): void {
                countdown.countdownVisible = !countdown.countdownVisible;
            }
        }

        Item {
            // Layout.leftMargin: 30
            // Layout.topMargin: 10
            // Layout.bottomMargin: 10

            anchors.fill: parent
            anchors.bottomMargin: 10

            opacity: countdown.countdownVisible ? 1.0 : 0.0


            Behavior on opacity {
                NumberAnimation {
                    id: countdownAnimation
                    duration: 200
                    easing.type: Easing.InOutQuad
                }
            }

            Rectangle {
                id: bgCount
                color: "transparent"
                radius: 10
                anchors.fill: parent
                implicitHeight: parent.height
                implicitWidth: parent.width

            }

            ColumnLayout {
                id: newCountdownContent
                anchors.fill: parent
                implicitHeight: parent.height
                implicitWidth: parent.width

                CountdownMain {
                    Layout.alignment: Qt.AlignCenter
                    Layout.fillHeight: true
                    Layout.fillWidth: true
                }
            }
        }
    }


    PanelWindow {
        id: sidebarRight

        property bool isVisible: false
        // opens on the monitor you are working on; SIDEBAR_SCREEN=<output> pins it
        property var target: null

        function open() {
            const pinned = Quickshell.env("SIDEBAR_SCREEN");
            const name = pinned || (Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "");
            const match = Quickshell.screens.find(s => s.name === name);
            if (match && !visible)
                target = match;
            isVisible = true;
        }

        // 0 -> 1: the whole sidebar's opacity; the cards inside fade up in turn
        property real reveal: 0

        screen: target
        implicitWidth: 460
        focusable: true
        color: "transparent"
        visible: isVisible || reveal > 0.001

        onIsVisibleChanged: {
            if (isVisible) {
                closeAnim.stop();
                openAnim.restart();
            } else {
                openAnim.stop();
                closeAnim.restart();
            }
        }

        anchors {
            top: true
            right: true
            bottom: true
        }

        NumberAnimation {
            id: openAnim
            target: sidebarRight
            property: "reveal"
            to: 1
            duration: 360
            easing.type: Easing.OutQuad
        }

        NumberAnimation {
            id: closeAnim
            target: sidebarRight
            property: "reveal"
            to: 0
            duration: 220
            easing.type: Easing.InQuad
        }

        IpcHandler {
            target: "sidebarRight"
            function toggle(): void {
                if (sidebarRight.isVisible)
                    sidebarRight.isVisible = false;
                else
                    sidebarRight.open();
            }
            function open(): void {
                sidebarRight.open();
            }
            function close(): void {
                sidebarRight.isVisible = false;
            }
            // qs ipc call sidebarRight openTab focus   (tasks|agenda|focus|commits|sea)
            function openTab(tab: string): void {
                sidebarRight.open();
                sidebarContent.selectKey(tab);
            }
        }

        Sidebar {
            id: sidebarContent
            anchors.fill: parent
            anchors.margins: 10
            anchors.leftMargin: 0
            shown: sidebarRight.isVisible
            opacity: sidebarRight.reveal
            onCloseRequested: sidebarRight.isVisible = false
        }
    }
    PanelWindow {
        id: linuxLogo
        color: "transparent"
        width: 300
        height: 100

        property bool isLogoVisisble: false
        visible: isLogoVisisble
        // opacity: linuxLogo.isLogoVisible ? 1.0 : 0.0


        property var modelData
        screen: modelData

        anchors {
            left: true
            bottom: true
        }

        mask: Region {
            item: content
        }

        IpcHandler {
            target: "linuxLogo"
            function toggleLogo(): void {
                linuxLogo.isLogoVisisble = !linuxLogo.isLogoVisisble;
            }
        }

        Item {
            // Layout.rightMargin: 10
            // Layout.bottomMargin: 40

            anchors.fill: parent

            ColumnLayout {
                id: content

                Text {
                    text: "Activate Linux"
                    color: "white"
                    font.pointSize: 22
                }

                Text {
                    text: "Go to settings to activate Linux :)"
                    color: "white"
                    font.pointSize: 14
                }
            }
        }
    }
}

