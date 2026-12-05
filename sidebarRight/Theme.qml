pragma Singleton
import QtQuick
import Quickshell

// One place for the whole look: Catppuccin Mocha, set to match the bar
// (crust pills, subtext highlight) and the dusk-over-the-sea wallpaper.
// Hairline rules and one lavender accent; the rest of the palette is here too.
Singleton {
    id: theme

    // catppuccin mocha
    readonly property color rosewater: "#f5e0dc"
    readonly property color flamingo: "#f2cdcd"
    readonly property color pink: "#f5c2e7"
    readonly property color mauve: "#cba6f7"
    readonly property color red: "#f38ba8"
    readonly property color maroon: "#eba0ac"
    readonly property color peach: "#fab387"
    readonly property color yellow: "#f9e2af"
    readonly property color green: "#a6e3a1"
    readonly property color teal: "#94e2d5"
    readonly property color sky: "#89dceb"
    readonly property color sapphire: "#74c7ec"
    readonly property color blue: "#89b4fa"
    readonly property color lavender: "#b4befe"
    readonly property color text: "#cdd6f4"
    readonly property color subtext1: "#bac2de"
    readonly property color subtext0: "#a6adc8"
    readonly property color overlay2: "#9399b2"
    readonly property color overlay1: "#7f849c"
    readonly property color overlay0: "#6c7086"
    readonly property color surface2: "#585b70"
    readonly property color surface1: "#45475a"
    readonly property color surface0: "#313244"
    readonly property color base: "#1e1e2e"
    readonly property color mantle: "#181825"
    readonly property color crust: "#11111b"

    // surfaces
    readonly property color ink: crust
    readonly property color card: Qt.alpha(crust, 0.93)
    readonly property color raised: surface0
    readonly property color hover: Qt.alpha(text, 0.05)

    // lines
    readonly property color line: surface0
    readonly property color lineStrong: surface2

    // text
    readonly property color paper: text
    readonly property color mute: subtext0
    readonly property color faint: overlay0
    readonly property color ghost: surface1

    // accent and signals
    readonly property color accent: lavender
    readonly property color accentSoft: Qt.alpha(accent, 0.14)
    readonly property color calm: teal        // breaks, reminders
    readonly property color dusk: pink        // the horizon in the wallpaper
    readonly property color good: green       // additions
    readonly property color bad: red          // deletions, delete buttons

    // colours for Canvas code: "#rrggbb", or "rgba(...)" with an alpha
    function css(c, a) {
        if (a === undefined)
            return String(c);
        return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + a + ")";
    }
    // blend two colours, t = 0 gives a, 1 gives b
    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1);
    }
    // "r,g,b" for the art engines
    function rgb(c) {
        return Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255);
    }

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
