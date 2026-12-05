pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import ".."
import "../components"
import "../art"
import "../art/SpecimenEngine.js" as Specimen
import "../art/SeaFanEngine.js" as SeaFan

// A small gallery under the sea. Pick a piece at the top; the choice is
// remembered. Only the chosen piece exists, and it only runs while this tab is
// on screen.
//
// Keys: <- -> piece · Up Down speed · Space pause · R restart
Item {
    id: page

    property bool active: false
    // from the player, for the pieces that listen
    property bool musicPlaying: false
    property real bass: 0
    property real treble: 0

    property int speedIndex: 1
    property bool paused: false
    readonly property var speeds: [0.5, 1, 2]

    readonly property var pieces: [
        { "key": "school", "label": "School", "title": "Fish murmuration", "hint": "move through the school", "credit": "after chaldea · 0bsd" },
        { "key": "turtle", "label": "Turtle", "title": "Sea turtle", "hint": "click to call it · click it to startle it", "credit": "painted in code" },
        { "key": "ring", "label": "Ring", "title": "Resonance", "hint": "bass squeezes it · treble ripples the rim", "credit": "after chaldea · 0bsd" },
        { "key": "specimen", "label": "Specimen", "title": "Specimen chamber", "hint": "move to attract · click to send a ripple", "credit": "after chaldea · 0bsd" },
        { "key": "fan", "label": "Sea fan", "title": "Sea fan", "hint": "a fractal coral · move to push the water", "credit": "fractal · original" }
    ]
    readonly property int current: Math.max(0, pieces.findIndex(p => p.key === Settings.seaPiece))
    readonly property var piece: pieces[current]
    // what is on stage right now (lags `current` during the crossfade)
    property int shownIndex: current
    readonly property bool listening: piece.key === "ring" || piece.key === "fan"

    function choose(i) {
        i = (i + pieces.length) % pieces.length;
        Settings.seaPiece = pieces[i].key;
    }

    function restart() {
        if (stage.item && stage.item.restart)
            stage.item.restart();
    }

    onCurrentChanged: swap.restart()

    function handleKey(event) {
        switch (event.key) {
        case Qt.Key_Space:
            paused = !paused;
            return true;
        case Qt.Key_R:
            restart();
            return true;
        case Qt.Key_Left:
            choose(current - 1);
            return true;
        case Qt.Key_Right:
            choose(current + 1);
            return true;
        case Qt.Key_Down:
            speedIndex = Math.max(0, speedIndex - 1);
            return true;
        case Qt.Key_Up:
            speedIndex = Math.min(speeds.length - 1, speedIndex + 1);
            return true;
        }
        return false;
    }

    // the water: crust at the surface, a little bluer toward the floor
    Rectangle {
        anchors.fill: parent
        anchors.margins: -Theme.pad + 1
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.crust }
            GradientStop { position: 0.55; color: Theme.mix(Theme.crust, Theme.base, 0.6) }
            GradientStop { position: 1.0; color: Theme.mix(Theme.crust, Theme.sapphire, 0.09) }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        Segmented {
            Layout.fillWidth: true
            options: page.pieces.map(p => p.label)
            currentIndex: page.current
            onActivated: i => page.choose(i)
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Mono {
                    text: page.piece.title
                    color: Theme.paper
                }
                Mono {
                    text: page.piece.hint
                    caps: false
                    color: Theme.faint
                }
            }
            Item { Layout.fillWidth: true }
            Mono {
                Layout.alignment: Qt.AlignTop
                text: !Theme.artMotion ? "still" : page.paused ? "paused"
                      : page.listening && page.musicPlaying ? "listening" : "live"
                color: page.paused || !Theme.artMotion ? Theme.faint : Theme.accent
            }
        }

        // the stage
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Loader {
                id: stage
                anchors.fill: parent
                sourceComponent: [schoolPiece, turtlePiece, ringPiece, specimenPiece, fanPiece][page.shownIndex]
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Segmented {
                implicitWidth: 150
                options: ["0.5×", "1×", "2×"]
                currentIndex: page.speedIndex
                onActivated: i => page.speedIndex = i
            }
            TickButton {
                glyph: String.fromCodePoint(page.paused ? 0xF040A : 0xF03E4)
                onClicked: page.paused = !page.paused
            }
            TickButton {
                glyph: String.fromCodePoint(0xF0709)
                onClicked: page.restart()
            }
            Item { Layout.fillWidth: true }
            Mono {
                text: page.piece.credit
                caps: false
                color: Theme.ghost
            }
        }
    }

    // fade the old piece out, swap, fade the new one in
    SequentialAnimation {
        id: swap
        NumberAnimation { target: stage; property: "opacity"; to: 0; duration: 160; easing.type: Easing.InQuad }
        ScriptAction { script: page.shownIndex = page.current }
        NumberAnimation { target: stage; property: "opacity"; to: 1; duration: 420; easing.type: Easing.OutQuad }
    }

    readonly property bool running: page.active && Theme.artMotion
    readonly property real speed: speeds[speedIndex]

    Component {
        id: schoolPiece
        Murmuration {
            active: page.running
            paused: page.paused
            speed: page.speed
            fps: 24
        }
    }

    Component {
        id: turtlePiece
        Turtle {
            active: page.running
            paused: page.paused
            speed: page.speed
        }
    }

    Component {
        id: ringPiece
        Resonance {
            active: page.running
            paused: page.paused
            speed: page.speed
            live: page.musicPlaying
            bass: page.bass
            treble: page.treble
            rows: 19
        }
    }

    Component {
        id: specimenPiece
        EngineCanvas {
            id: specimen
            active: page.running
            paused: page.paused
            fps: 30
            Component.onCompleted: {
                const e = Specimen.createEngine();
                e.configure({ "line": Theme.rgb(Theme.text), "accent": Theme.rgb(Theme.pink), "speed": page.speed });
                engine = e;
            }
            onTick: engine.configure({ "speed": page.speed })
            function restart() {
                engine.reset();
                engine.ripple();
            }
        }
    }

    Component {
        id: fanPiece
        EngineCanvas {
            active: page.running
            paused: page.paused
            fps: 24
            Component.onCompleted: {
                const e = SeaFan.createEngine();
                e.configure({ "stem": Theme.rgb(Theme.teal), "tip": Theme.rgb(Theme.lavender), "bloom": Theme.rgb(Theme.pink), "snow": Theme.rgb(Theme.text) });
                engine = e;
            }
            onTick: {
                engine.configure({ "speed": page.speed });
                engine.feed(page.musicPlaying, page.bass);
            }
            function restart() {
                engine.reset();
            }
        }
    }
}
