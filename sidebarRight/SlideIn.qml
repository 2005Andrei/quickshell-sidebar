import QtQuick

// Horizontal slide used when the sidebar opens. Attach with `transform: SlideIn { shown: ... }`.
Translate {
    id: slide
    property bool shown: false
    property int delay: 0
    property real distance: 40

    x: shown ? 0 : distance

    Behavior on x {
        SequentialAnimation {
            PauseAnimation { duration: slide.delay }
            NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
        }
    }
}
