pragma ComponentBehavior: Bound
import QtQuick
import ".."

// A row of square dots, `value` (0..1) of them lit.
Row {
    id: meter

    property real value: 0
    property int count: 10
    property color lit: Theme.paper
    property color hot: Theme.accent
    property real hotAbove: 0.85

    spacing: 2

    Repeater {
        model: meter.count

        Rectangle {
            required property int index
            readonly property bool on: (index + 0.5) / meter.count <= meter.value
            width: 3
            height: 3
            color: on ? (meter.value >= meter.hotAbove ? meter.hot : meter.lit) : Theme.ghost
            Behavior on color { ColorAnimation { duration: Theme.med } }
        }
    }
}
