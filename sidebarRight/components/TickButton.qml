import QtQuick
import ".."

// Flat button: an icon glyph or a short mono label. Hover lifts the fill,
// press squeezes it, `active` paints it with the accent.
Rectangle {
    id: btn

    property string glyph: ""
    property string text: ""
    property bool active: false
    property bool enabledState: true
    property real glyphSize: 13
    property real glyphRotation: 0
    property color tint: Theme.paper
    readonly property bool hovered: mouse.containsMouse

    signal clicked()

    implicitWidth: text !== "" ? label.implicitWidth + 22 : 28
    implicitHeight: 28
    radius: Theme.radius
    opacity: enabledState ? 1 : 0.35
    color: active ? Theme.accent : mouse.pressed ? Qt.alpha(Theme.paper, 0.09) : hovered ? Theme.hover : "transparent"
    border.width: text !== "" ? 1 : 0
    border.color: active ? Theme.accent : hovered ? Theme.lineStrong : Theme.line
    scale: mouse.pressed ? 0.92 : 1

    Icon {
        anchors.centerIn: parent
        visible: btn.glyph !== ""
        glyph: btn.glyph
        rotation: btn.glyphRotation
        font.pixelSize: btn.glyphSize
        color: btn.active ? Theme.ink : btn.hovered ? btn.tint : Theme.mute

        Behavior on color { ColorAnimation { duration: Theme.fast } }
    }

    Mono {
        id: label
        anchors.centerIn: parent
        visible: btn.text !== ""
        text: btn.text
        color: btn.active ? Theme.ink : btn.hovered ? Theme.paper : Theme.mute
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: btn.enabledState
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.clicked()
    }

    Behavior on color { ColorAnimation { duration: Theme.fast } }
    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
}
