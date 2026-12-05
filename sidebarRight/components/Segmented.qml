pragma ComponentBehavior: Bound
import QtQuick
import ".."

// Mono segmented switch. The thumb is a hairline box with an accent underline
// that stretches toward its new slot before the trailing edge catches up.
Item {
    id: seg

    property var options: []      // strings, or { label, count }
    property int currentIndex: 0
    property color accent: Theme.accent
    property real leftEdge: 0
    property real rightEdge: slot
    readonly property real slot: width / Math.max(1, options.length)

    signal activated(int index)

    implicitHeight: 26
    implicitWidth: 180

    function snap() {
        leftEdge = currentIndex * slot;
        rightEdge = (currentIndex + 1) * slot;
    }

    onSlotChanged: if (!anim.running) snap()
    Component.onCompleted: snap()
    onCurrentIndexChanged: {
        const toRight = (currentIndex + 1) * slot > rightEdge;
        lead.property = toRight ? "rightEdge" : "leftEdge";
        lead.to = toRight ? (currentIndex + 1) * slot : currentIndex * slot;
        trail.property = toRight ? "leftEdge" : "rightEdge";
        trail.to = toRight ? currentIndex * slot : (currentIndex + 1) * slot;
        anim.restart();
    }

    ParallelAnimation {
        id: anim
        NumberAnimation { id: lead; target: seg; duration: 180; easing.type: Easing.OutCubic }
        NumberAnimation { id: trail; target: seg; duration: 360; easing.type: Easing.OutCubic }
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.width: 1
        border.color: Theme.line
        radius: Theme.radius
    }

    Rectangle {
        x: seg.leftEdge
        width: seg.rightEdge - seg.leftEdge
        height: parent.height
        radius: Theme.radius
        color: Qt.alpha(seg.accent, 0.12)
        border.width: 1
        border.color: Qt.alpha(seg.accent, 0.55)

        Rectangle {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 12
            height: 2
            color: seg.accent
        }
    }

    Row {
        anchors.fill: parent

        Repeater {
            model: seg.options

            Item {
                id: opt
                required property var modelData
                required property int index
                readonly property bool active: seg.currentIndex === index
                readonly property string label: typeof modelData === "string" ? modelData : modelData.label
                readonly property int count: typeof modelData === "string" ? -1 : (modelData.count ?? -1)

                width: seg.slot
                height: seg.height

                Row {
                    anchors.centerIn: parent
                    spacing: 6

                    Mono {
                        anchors.verticalCenter: parent.verticalCenter
                        text: opt.label
                        color: opt.active ? Theme.paper : optMouse.containsMouse ? Theme.mute : Theme.faint
                        Behavior on color { ColorAnimation { duration: Theme.fast } }
                    }
                    Mono {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: opt.count > 0
                        text: Theme.pad2(opt.count)
                        color: opt.active ? seg.accent : Theme.faint
                    }
                }

                MouseArea {
                    id: optMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (seg.currentIndex !== opt.index)
                            seg.activated(opt.index);
                    }
                }
            }
        }
    }
}
