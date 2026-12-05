import QtQuick
import ".."

// A card: square-ish, hairline frame, and vermilion registration ticks in two
// opposite corners. `label` prints a tiny catalogue number on the top rule.
Rectangle {
    id: panel

    property string label: ""
    property bool ticks: true

    color: Theme.card
    radius: Theme.radius
    border.width: 1
    border.color: Theme.line

    Rectangle { z: 10; visible: panel.ticks; x: 0; y: 0; width: 8; height: 1; color: Theme.accent }
    Rectangle { z: 10; visible: panel.ticks; x: 0; y: 0; width: 1; height: 8; color: Theme.accent }
    Rectangle { z: 10; visible: panel.ticks; x: panel.width - 8; y: panel.height - 1; width: 8; height: 1; color: Theme.accent }
    Rectangle { z: 10; visible: panel.ticks; x: panel.width - 1; y: panel.height - 8; width: 1; height: 8; color: Theme.accent }

    Rectangle {
        z: 10
        visible: panel.label !== ""
        x: panel.width - width - 14
        y: -height / 2
        width: tag.implicitWidth + 10
        height: tag.implicitHeight
        color: Theme.ink

        Mono {
            id: tag
            anchors.centerIn: parent
            text: panel.label
            font.pixelSize: 8
            color: Theme.faint
        }
    }
}
