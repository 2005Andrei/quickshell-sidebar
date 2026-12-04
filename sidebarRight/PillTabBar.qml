pragma ComponentBehavior: Bound
import QtQuick

// Equal-width tabs with a sliding pill. The pill's leading edge moves first and
// the trailing edge catches up with a little overshoot, so it stretches between tabs.
Item {
    id: bar

    property var tabs: []
    property int currentIndex: 0
    property color accent: "#5d5fef"
    property color textColor: "white"
    property color unselectedColor: "#8f90a6"

    signal tabClicked(int index)

    implicitHeight: 30

    readonly property real tabWidth: width / Math.max(1, tabs.length)
    property real leftEdge: 0
    property real rightEdge: tabWidth
    property int previousIndex: 0

    function snap() {
        leftEdge = currentIndex * tabWidth;
        rightEdge = (currentIndex + 1) * tabWidth;
    }

    onTabWidthChanged: if (!pillAnim.running) snap()
    Component.onCompleted: {
        previousIndex = currentIndex;
        snap();
    }

    onCurrentIndexChanged: {
        const right = currentIndex > previousIndex;
        previousIndex = currentIndex;
        leadAnim.property = right ? "rightEdge" : "leftEdge";
        leadAnim.to = right ? (currentIndex + 1) * tabWidth : currentIndex * tabWidth;
        trailAnim.property = right ? "leftEdge" : "rightEdge";
        trailAnim.to = right ? currentIndex * tabWidth : (currentIndex + 1) * tabWidth;
        pillAnim.restart();
    }

    ParallelAnimation {
        id: pillAnim
        NumberAnimation {
            id: leadAnim
            target: bar
            duration: 200
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            id: trailAnim
            target: bar
            duration: 380
            easing.type: Easing.OutBack
            easing.overshoot: 1.2
        }
    }

    Rectangle {
        x: bar.leftEdge
        width: Math.max(height, bar.rightEdge - bar.leftEdge)
        height: bar.height
        radius: 15
        color: bar.accent
    }

    Row {
        anchors.fill: parent

        Repeater {
            model: bar.tabs

            Item {
                id: tab
                required property string modelData
                required property int index
                readonly property bool selected: bar.currentIndex === index

                width: bar.tabWidth
                height: bar.height

                Text {
                    anchors.centerIn: parent
                    text: tab.modelData
                    color: tab.selected ? bar.textColor : (tabMouse.containsMouse ? Qt.lighter(bar.unselectedColor, 1.25) : bar.unselectedColor)
                    font.pixelSize: 16

                    Behavior on color {
                        ColorAnimation { duration: 150 }
                    }
                }

                MouseArea {
                    id: tabMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: bar.tabClicked(tab.index)
                }
            }
        }
    }
}
