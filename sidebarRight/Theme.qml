pragma Singleton
import QtQuick
import Quickshell

// One place for the whole look. Ink on near-black, warm paper text, hairline
// rules and a single vermilion accent (after the Chaldea widget library).
Singleton {
    id: theme

    // surfaces
    readonly property color ink: "#050506"
    readonly property color card: Qt.rgba(10 / 255, 10 / 255, 11 / 255, 0.94)
    readonly property color raised: "#141315"
    readonly property color hover: Qt.rgba(1, 1, 1, 0.045)

    // lines
    readonly property color line: "#262223"
    readonly property color lineStrong: "#4a4240"

    // text
    readonly property color paper: "#ece8e1"
    readonly property color mute: "#9d958f"
    readonly property color faint: "#5f5853"
    readonly property color ghost: "#38332f"

    // accent and signals
    readonly property color accent: "#e2452b"
    readonly property color accentSoft: Qt.alpha(accent, 0.16)
    readonly property color calm: "#b9c4ff"   // breaks, reminders
    readonly property color good: "#9fd49a"   // additions
    readonly property color bad: "#f0766a"    // deletions, delete buttons

    // type
    readonly property string sans: "Geist"
    readonly property string mono: "Geist Mono"
    readonly property string icons: "Symbols Nerd Font"
    readonly property string weather: "Weather Icons"

    // rhythm
    readonly property int gap: 8
    readonly property int pad: 16
    readonly property int radius: 3

    // motion. SIDEBAR_STILL=1 freezes the generative art on a single frame.
    readonly property bool artMotion: Quickshell.env("SIDEBAR_STILL") !== "1"
    readonly property int fast: 140
    readonly property int med: 260
    readonly property int slow: 420

    function pad2(n) {
        return String(n).padStart(2, "0");
    }
}
