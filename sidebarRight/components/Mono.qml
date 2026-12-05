import QtQuick
import ".."

// Technical label: monospace, small, tracked out. The default text style for
// anything that reads like an instrument panel.
Text {
    property bool caps: true

    color: Theme.mute
    font.family: Theme.mono
    font.pixelSize: 10
    font.letterSpacing: caps ? 1.1 : 0.2
    font.capitalization: caps ? Font.AllUppercase : Font.MixedCase
    textFormat: Text.PlainText
    renderType: Text.NativeRendering
}
