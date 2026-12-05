import QtQuick

// Staggered entrance: drifts in from the right after `delay` when shown, and
// leaves immediately (and quicker) when hidden.
Translate {
    id: slide

    property bool shown: false
    property int delay: 0
    property real distance: 60

    x: shown ? 0 : distance

    Behavior on x {
        SequentialAnimation {
            PauseAnimation {
                duration: slide.shown ? slide.delay : 0
            }

            NumberAnimation {
                duration: slide.shown ? 640 : 200
                easing.type: slide.shown ? Easing.OutQuint : Easing.InCubic
            }
        }
    }
}
