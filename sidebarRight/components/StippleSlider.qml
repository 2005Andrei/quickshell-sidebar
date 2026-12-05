pragma ComponentBehavior: Bound
import QtQuick
import ".."

// Percentage control after Chaldea's "Stipple Blade": a solid fill meets a
// three-row dotted track at a thin blade. Drag, click, or scroll.
Item {
    id: root

    property real value: 0          // 0..1
    property string label: ""
    property string glyph: ""
    property color accent: Theme.paper
    property bool dragging: mouse.pressed

    signal moved(real value)

    implicitHeight: 26
    implicitWidth: 200

    function setFrom(x) {
        const v = Math.max(0, Math.min(1, (x - track.x) / track.width));
        root.moved(v);
    }

    Icon {
        id: icon
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: root.glyph !== "" ? 18 : 0
        glyph: root.glyph
        font.pixelSize: 12
        color: mouse.containsMouse ? Theme.paper : Theme.mute
    }

    Item {
        id: track
        anchors.left: icon.right
        anchors.leftMargin: root.glyph !== "" ? 8 : 0
        anchors.right: pct.left
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        height: 10
        clip: true

        readonly property int columns: Math.max(0, Math.floor((width - 2) / 5) + 1)
        readonly property real fill: width * Math.max(0, Math.min(1, root.value))

        Repeater {
            model: track.columns * 3

            Rectangle {
                required property int index
                x: Math.floor(index / 3) * 5
                y: (index % 3) * 4
                visible: x >= track.fill + 3
                width: 2
                height: 2
                radius: 1
                color: Theme.faint
            }
        }

        Rectangle {
            width: track.fill
            height: track.height
            color: root.accent
            opacity: 0.92
        }
    }

    Rectangle {
        x: track.x + track.fill - 1
        anchors.verticalCenter: track.verticalCenter
        width: 3
        height: root.dragging || mouse.containsMouse ? 20 : 16
        color: Theme.paper
        border.width: 2
        border.color: Theme.ink
        Behavior on height { NumberAnimation { duration: Theme.fast } }
    }

    Mono {
        id: pct
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 30
        horizontalAlignment: Text.AlignRight
        text: Math.round(root.value * 100)
        color: Theme.mute
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        onPressed: e => root.setFrom(e.x)
        onPositionChanged: e => { if (pressed) root.setFrom(e.x); }
        onWheel: e => root.moved(Math.max(0, Math.min(1, root.value + (e.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
}
