import QtQuick
import QtQuick.Layouts
import ".."
import "../components"
import "../art"

// A quiet room: the murmuration, full height. Move through the school to
// part it. Runs only while this tab is on screen.
Item {
    id: page

    property bool active: false
    property int speedIndex: 1
    readonly property var speeds: [0.5, 1, 2]

    function handleKey(event) {
        switch (event.key) {
        case Qt.Key_Space:
            school.paused = !school.paused;
            return true;
        case Qt.Key_R:
            school.restart();
            return true;
        case Qt.Key_Left:
            speedIndex = Math.max(0, speedIndex - 1);
            return true;
        case Qt.Key_Right:
            speedIndex = Math.min(speeds.length - 1, speedIndex + 1);
            return true;
        }
        return false;
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: -Theme.pad + 1
        color: Theme.ink
    }

    Murmuration {
        id: school
        anchors.fill: parent
        anchors.topMargin: 18
        anchors.bottomMargin: 30
        active: page.active && Theme.artMotion
        speed: page.speeds[page.speedIndex]
        fps: 24
    }

    ColumnLayout {
        anchors.left: parent.left
        anchors.top: parent.top
        spacing: 2

        Mono {
            text: "Fish murmuration"
            color: Theme.paper
        }
        Mono {
            text: "move through the school"
            caps: false
            color: Theme.faint
        }
    }

    Mono {
        anchors.right: parent.right
        anchors.top: parent.top
        text: !Theme.artMotion ? "still" : school.paused ? "paused" : "live"
        color: school.paused || !Theme.artMotion ? Theme.faint : Theme.accent
    }

    RowLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        spacing: 6

        Segmented {
            implicitWidth: 150
            options: ["0.5×", "1×", "2×"]
            currentIndex: page.speedIndex
            onActivated: i => page.speedIndex = i
        }
        TickButton {
            glyph: String.fromCodePoint(school.paused ? 0xF040A : 0xF03E4)
            onClicked: school.paused = !school.paused
        }
        TickButton {
            glyph: String.fromCodePoint(0xF0709)
            onClicked: school.restart()
        }
        Item { Layout.fillWidth: true }
        Mono {
            text: "after chaldea · 0bsd"
            caps: false
            color: Theme.ghost
        }
    }
}
