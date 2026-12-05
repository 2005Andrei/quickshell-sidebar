import QtQuick
import ".."

// A card: square-ish, hairline frame, and accent registration ticks in two
// opposite corners. `label` prints a small catalogue number on the top rule.
Rectangle {
    id: panel

    property string label: ""
    property bool ticks: true
    // 0..1: how much of the corner ticks is drawn (the sidebar animates it on open)
    property real drawn: 1
    readonly property real tickLen: 8 * drawn

    color: Theme.card
    radius: Theme.radius
    border.width: 1
    border.color: Theme.line

    Rectangle { z: 10; visible: panel.ticks; x: 0; y: 0; width: panel.tickLen; height: 1; color: Theme.accent }
    Rectangle { z: 10; visible: panel.ticks; x: 0; y: 0; width: 1; height: panel.tickLen; color: Theme.accent }
    Rectangle { z: 10; visible: panel.ticks; x: panel.width - panel.tickLen; y: panel.height - 1; width: panel.tickLen; height: 1; color: Theme.accent }
    Rectangle { z: 10; visible: panel.ticks; x: panel.width - 1; y: panel.height - panel.tickLen; width: 1; height: panel.tickLen; color: Theme.accent }

    Rectangle {
        z: 10
        visible: panel.label !== ""
        opacity: panel.drawn
        x: panel.width - width - 14
        y: -height / 2
        width: tag.implicitWidth + 10
        height: tag.implicitHeight
        color: Theme.ink

        Mono {
            id: tag
            anchors.centerIn: parent
            text: panel.label
            font.pixelSize: 9
            color: Theme.overlay1
        }
    }
}
