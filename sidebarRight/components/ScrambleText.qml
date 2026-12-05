import QtQuick
import ".."

// Decode effect: characters resolve left to right out of a glyph soup.
// Call play() (or change `text`) to run it.
Mono {
    id: scramble

    property string target: ""
    property real progress: 1
    readonly property string soup: "▖▗▘▙▚▛▜▝▞▟░▒/\\<>[]{}=+*#%&01"

    text: render(progress)

    function render(p) {
        const n = target.length;
        const solid = Math.floor(n * p);
        let out = target.slice(0, solid);
        for (let i = solid; i < n; i++)
            out += target[i] === " " ? " " : (i - solid < 6 ? soup[Math.floor(Math.random() * soup.length)] : "");
        return out;
    }

    function play() {
        anim.restart();
    }

    onTargetChanged: play()

    NumberAnimation {
        id: anim
        target: scramble
        property: "progress"
        from: 0
        to: 1
        duration: Math.max(420, scramble.target.length * 32)
        easing.type: Easing.OutQuad
    }
}
