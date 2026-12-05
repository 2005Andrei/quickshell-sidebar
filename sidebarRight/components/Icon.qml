import QtQuick
import ".."

Text {
    property string glyph: ""

    text: glyph
    color: Theme.mute
    font.family: Theme.icons
    font.pixelSize: 13
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
}
