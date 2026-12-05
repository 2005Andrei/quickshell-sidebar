pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import ".."
import "../components"

// Whatever is playing (Spotify, a browser, mpv...) over MPRIS. Album art is
// printed as a halftone until you hover it; cava draws the spectrum in dots.
//
// Two pages side by side: the player, and a Spotify search. Swipe sideways on
// the touchpad, drag, click the marks at the bottom, or press / to search.
Panel {
    id: root

    property bool active: true
    property string pinned: ""
    readonly property var players: Mpris.players.values
    readonly property var player: {
        const list = players;
        return list.find(p => p.dbusName === pinned)
            || list.find(p => p.isPlaying)
            || list.find(p => (p.identity || "").toLowerCase() === "spotify")
            || list[0] || null;
    }
    readonly property bool playing: !!player && player.isPlaying
    readonly property real length: player && player.lengthSupported ? Math.max(0, player.length) : 0
    readonly property bool canSeek: !!player && player.canSeek && player.positionSupported && length > 0
    property real position: 0
    // low and high ends of the spectrum (0..1), for anything that wants to dance
    readonly property real bass: spectrum.bass
    readonly property real treble: spectrum.treble

    // 0 the player, 1 search
    property int page: 0
    // live horizontal drag, in pixels
    property real dragShift: 0
    readonly property real offset: Math.max(0, Math.min(width, page * width - dragShift))
    // the offset as drawn: follows a drag directly, eases otherwise
    readonly property real shown: shownAnimated
    property real shownAnimated: offset
    Behavior on shownAnimated {
        enabled: !swipe.active
        NumberAnimation { duration: 420; easing.type: Easing.OutCubic }
    }

    // Both pages share the player's height, so sliding between them never
    // resizes the card (and with it everything below). Only with nothing
    // playing does the search page need to open the card up.
    implicitHeight: player ? playerColumn.implicitHeight + 22 : (page === 1 ? 236 : 52)
    clip: true

    Behavior on implicitHeight { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }

    function fmt(s) {
        s = Math.max(0, Math.floor(s));
        return Math.floor(s / 60) + ":" + Theme.pad2(s % 60);
    }

    function cyclePlayer() {
        if (players.length < 2)
            return;
        const i = players.indexOf(player);
        pinned = players[(i + 1) % players.length].dbusName;
    }

    function showPage(i) {
        page = Math.max(0, Math.min(1, i));
        // take keyboard focus once the slide has landed: focusing a field talks
        // to the compositor's input method, which would hitch the animation
        if (page === 1) {
            focusLater.restart();
        } else {
            focusLater.stop();
            search.releaseField();
        }
    }
    Timer { id: focusLater; interval: 440; onTriggered: if (root.page === 1) search.focusField() }

    function togglePlaying() {
        if (player && player.canTogglePlaying)
            player.togglePlaying();
    }

    onPlayerChanged: syncPosition()
    function syncPosition() {
        position = player && player.positionSupported ? player.position : 0;
    }

    Connections {
        target: root.player
        ignoreUnknownSignals: true
        function onPositionChanged() { root.syncPosition(); }
        function onPostTrackChanged() {
            root.syncPosition();
            trackIntro.restart();
        }
    }

    // MPRIS does not push position updates; ask for one every second
    Timer {
        interval: 1000
        repeat: true
        running: root.active && root.playing
        triggeredOnStart: true
        onTriggered: if (root.player) root.player.positionChanged()
    }

    // ------------------------------------------------------------ swiping
    // two-finger swipe on a touchpad (or a sideways wheel)
    property real wheelAcc: 0
    WheelHandler {
        orientation: Qt.Horizontal
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const d = event.pixelDelta.x !== 0 ? event.pixelDelta.x : event.angleDelta.x / 2;
            if (wheelCool.running)
                return;
            root.wheelAcc += d;
            wheelReset.restart();
            if (Math.abs(root.wheelAcc) > 70) {
                root.showPage(root.page + (root.wheelAcc < 0 ? 1 : -1));
                root.wheelAcc = 0;
                wheelCool.restart();
            }
        }
    }
    Timer { id: wheelReset; interval: 220; onTriggered: root.wheelAcc = 0 }
    Timer { id: wheelCool; interval: 450 }

    // or drag it with the pointer (anywhere that isn't a control)
    DragHandler {
        id: swipe
        target: null
        xAxis.enabled: true
        yAxis.enabled: false
        onTranslationChanged: root.dragShift = translation.x
        onActiveChanged: {
            if (!active) {
                const shift = root.dragShift;
                root.dragShift = 0;
                if (Math.abs(shift) > 50)
                    root.showPage(root.page + (shift < 0 ? 1 : -1));
            }
        }
    }

    // ------------------------------------------------------------ page 1: player
    Item {
        id: playerPage
        x: -root.shown
        width: root.width
        height: root.height
        opacity: 1 - root.shown / Math.max(1, root.width) * 0.8

        // ------------------------------------------------------------ empty state
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.pad
            anchors.rightMargin: 10
            visible: !root.player
            spacing: 10

            Icon {
                glyph: String.fromCodePoint(0xF0387)
                color: Theme.faint
            }
            Mono {
                Layout.fillWidth: true
                text: "No signal // nothing playing"
                color: Theme.faint
            }
            TickButton {
                text: "Open Spotify"
                onClicked: Quickshell.execDetached(["spotify"])
            }
            TickButton {
                glyph: String.fromCodePoint(0xF0349)
                onClicked: root.showPage(1)
            }
        }

        // ------------------------------------------------------------ player
        ColumnLayout {
            id: playerColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.pad
            anchors.topMargin: 12
            visible: !!root.player
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Mono {
                    text: "Source // " + (root.player ? root.player.identity || "player" : "")
                    color: Theme.faint
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
                Rectangle {
                    id: liveDot
                    width: 5
                    height: 5
                    color: root.playing ? Theme.accent : Theme.faint
                    SequentialAnimation on opacity {
                        running: root.playing && root.active
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.2; duration: 700 }
                        NumberAnimation { to: 1; duration: 700 }
                        onRunningChanged: if (!running) liveDot.opacity = 1
                    }
                }
                Mono {
                    text: root.playing ? "Playing" : root.player && root.player.playbackState === MprisPlaybackState.Stopped ? "Stopped" : "Paused"
                    color: root.playing ? Theme.paper : Theme.mute
                }
                TickButton {
                    visible: root.players.length > 1
                    implicitWidth: 22
                    implicitHeight: 18
                    glyph: String.fromCodePoint(0xF04E1)
                    glyphSize: 11
                    onClicked: root.cyclePlayer()
                }
                // over to the search page (also: swipe, or /)
                TickButton {
                    implicitWidth: 22
                    implicitHeight: 18
                    glyph: String.fromCodePoint(0xF0349)
                    glyphSize: 11
                    onClicked: root.showPage(1)
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 14

                Halftone {
                    Layout.preferredWidth: 104
                    Layout.preferredHeight: 104
                    source: root.player ? root.player.trackArtUrl : ""
                }

                ColumnLayout {
                    id: info
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 2

                    transform: Translate { id: infoShift }

                    ParallelAnimation {
                        id: trackIntro
                        NumberAnimation { target: info; property: "opacity"; from: 0; to: 1; duration: Theme.med }
                        NumberAnimation { target: infoShift; property: "y"; from: 8; to: 0; duration: Theme.slow; easing.type: Easing.OutCubic }
                    }

                    Sans {
                        Layout.fillWidth: true
                        text: root.player ? root.player.trackTitle || "Untitled" : ""
                        font.pixelSize: 17
                        font.weight: Font.Medium
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        lineHeight: 0.95
                    }
                    Sans {
                        Layout.fillWidth: true
                        text: root.player ? root.player.trackArtist || "Unknown artist" : ""
                        font.pixelSize: 13
                        color: Theme.mute
                        elide: Text.ElideRight
                    }
                    Mono {
                        Layout.fillWidth: true
                        text: root.player ? root.player.trackAlbum || "" : ""
                        color: Theme.faint
                        elide: Text.ElideRight
                    }

                    Item { Layout.fillHeight: true }

                    Spectrum {
                        id: spectrum
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        live: root.active && root.playing
                    }
                }
            }

            Seek {
                Layout.fillWidth: true
                Layout.preferredHeight: 26
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 2

                TickButton {
                    glyph: String.fromCodePoint(0xF049D)
                    visible: !!root.player && root.player.shuffleSupported
                    tint: Theme.accent
                    active: false
                    opacity: !!root.player && root.player.shuffle ? 1 : 0.45
                    onClicked: root.player.shuffle = !root.player.shuffle
                }
                TickButton {
                    glyph: String.fromCodePoint(0xF04AE)
                    enabledState: !!root.player && root.player.canGoPrevious
                    onClicked: root.player.previous()
                }
                TickButton {
                    implicitWidth: 44
                    glyph: String.fromCodePoint(root.playing ? 0xF03E4 : 0xF040A)
                    glyphSize: 15
                    active: true
                    enabledState: !!root.player && root.player.canTogglePlaying
                    onClicked: root.togglePlaying()
                }
                TickButton {
                    glyph: String.fromCodePoint(0xF04AD)
                    enabledState: !!root.player && root.player.canGoNext
                    onClicked: root.player.next()
                }
                TickButton {
                    visible: !!root.player && root.player.loopSupported
                    glyph: String.fromCodePoint(!!root.player && root.player.loopState === MprisLoopState.Track ? 0xF0458 : 0xF0456)
                    opacity: !!root.player && root.player.loopState !== MprisLoopState.None ? 1 : 0.45
                    onClicked: {
                        const s = root.player.loopState;
                        root.player.loopState = s === MprisLoopState.None ? MprisLoopState.Playlist : s === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None;
                    }
                }

                Item { Layout.fillWidth: true }

                Volume {
                    Layout.preferredWidth: 150
                }
            }
        }
    }

    // ------------------------------------------------------------ page 2: search
    SpotifySearch {
        id: search
        x: root.width - root.shown
        width: root.width
        height: root.height
        opacity: 0.2 + root.shown / Math.max(1, root.width) * 0.8
        visible: root.shown > 1
        active: root.active && root.page === 1
        spotify: root.players.find(p => (p.identity || "").toLowerCase() === "spotify") || null
        onBack: root.showPage(0)
        onPlayed: backLater.restart()
    }
    Timer { id: backLater; interval: 700; onTriggered: root.showPage(0) }

    // which page: two short marks on the bottom edge
    Row {
        z: 20
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 4
        spacing: 4

        Repeater {
            model: 2
            Rectangle {
                required property int index
                width: root.page === index ? 14 : 6
                height: 2
                radius: 1
                color: root.page === index ? Theme.accent : markMouse.containsMouse ? Theme.mute : Theme.ghost
                Behavior on width { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: Theme.fast } }

                MouseArea {
                    id: markMouse
                    anchors.fill: parent
                    anchors.margins: -5
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.showPage(parent.index)
                }
            }
        }
    }

    // ------------------------------------------------------------ pieces

    // Album art printed as a grid of paper-coloured dots whose size follows the
    // brightness underneath. Hovering crossfades to the real cover.
    component Halftone: Item {
        id: art

        property string source: ""
        property string loaded: ""
        property bool hovered: artHover.hovered
        readonly property int grid: 26

        onSourceChanged: {
            if (loaded && loaded !== source)
                dots.unloadImage(loaded);
            loaded = source;
            if (source)
                dots.loadImage(source);
            dots.requestPaint();
        }

        HoverHandler { id: artHover }

        Rectangle {
            anchors.fill: parent
            color: Theme.ink
            border.width: 1
            border.color: Theme.line
        }

        Image {
            id: cover
            anchors.fill: parent
            anchors.margins: 1
            source: art.source
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 208
            sourceSize.height: 208
            opacity: art.hovered ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.med } }
        }

        Canvas {
            id: dots
            anchors.fill: parent
            anchors.margins: 1
            opacity: art.hovered ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: Theme.med } }

            onImageLoaded: requestPaint()

            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const n = art.grid, cell = width / n;
                const src = art.source;

                if (src && isImageLoaded(src) && !isImageError(src)) {
                    ctx.drawImage(src, 0, 0, n, n);
                    const px = ctx.getImageData(0, 0, n, n).data;
                    ctx.clearRect(0, 0, width, height);
                    ctx.fillStyle = Theme.css(Theme.paper);
                    ctx.beginPath();
                    for (let y = 0; y < n; y++) {
                        for (let x = 0; x < n; x++) {
                            const i = (y * n + x) * 4;
                            const lum = (px[i] * 0.3 + px[i + 1] * 0.59 + px[i + 2] * 0.11) / 255;
                            const r = cell * 0.52 * Math.sqrt(lum);
                            if (r < 0.35)
                                continue;
                            const cx = (x + 0.5) * cell, cy = (y + 0.5) * cell;
                            ctx.moveTo(cx + r, cy);
                            ctx.arc(cx, cy, r, 0, Math.PI * 2);
                        }
                    }
                    ctx.fill();
                } else {
                    // no art: a quiet dotted target
                    ctx.fillStyle = Theme.css(Theme.ghost);
                    ctx.beginPath();
                    for (let y = 0; y < n; y++)
                        for (let x = 0; x < n; x++) {
                            const dx = x - n / 2 + 0.5, dy = y - n / 2 + 0.5;
                            const d = Math.sqrt(dx * dx + dy * dy);
                            if (Math.abs(d % 4 - 2) < 0.6)
                                ctx.rect((x + 0.5) * cell - 0.8, (y + 0.5) * cell - 0.8, 1.6, 1.6);
                        }
                    ctx.fill();
                }
            }
        }

        Rectangle { x: art.width - 12; y: 0; width: 12; height: 2; color: Theme.accent }
    }

    // cava, drawn as columns of square dots
    component Spectrum: Item {
        id: spec

        property bool live: false
        property var bars: []
        readonly property int rows: 6
        readonly property real bass: level(0, 5)
        readonly property real treble: level(14, 28)

        function level(from, to) {
            let sum = 0, n = 0;
            for (let i = from; i < Math.min(to, bars.length); i++, n++)
                sum += bars[i];
            return n ? sum / n / 60 : 0;
        }

        onLiveChanged: if (!live) { bars = []; canvas.requestPaint(); }

        Process {
            running: spec.live
            command: ["cava", "-p", Quickshell.shellDir + "/scripts/cava/sidebar.conf"]
            stdout: SplitParser {
                onRead: data => {
                    spec.bars = data.split(";").filter(s => s !== "").map(Number);
                    canvas.requestPaint();
                }
            }
        }

        Canvas {
            id: canvas
            anchors.fill: parent
            Component.onCompleted: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const count = 28, colW = width / count, rowH = height / spec.rows, d = 2.4;
                for (let c = 0; c < count; c++) {
                    const v = (spec.bars[c] || 0) / 60;
                    const lit = Math.round(v * spec.rows);
                    for (let r = 0; r < spec.rows; r++) {
                        const on = r < lit;
                        ctx.fillStyle = on ? (r === lit - 1 && v > 0.8 ? Theme.css(Theme.dusk) : Theme.css(Theme.mix(Theme.accent, Theme.paper, r / (spec.rows - 1)))) : Theme.css(Theme.line);
                        ctx.fillRect(c * colW + (colW - d) / 2, height - (r + 1) * rowH + (rowH - d) / 2, d, d);
                    }
                }
            }
        }
    }

    // a ruler of hairlines; the played part is text, the playhead the accent
    component Seek: Item {
        id: seek

        readonly property real frac: root.length > 0 ? Math.min(1, root.position / root.length) : 0
        readonly property int ticks: Math.floor(width / 5)
        property real hoverFrac: -1

        Item {
            id: ruler
            anchors.left: parent.left
            anchors.right: parent.right
            height: 10

            Repeater {
                model: seek.ticks

                Rectangle {
                    required property int index
                    readonly property real at: index / Math.max(1, seek.ticks - 1)
                    x: at * (ruler.width - 1)
                    anchors.bottom: parent.bottom
                    width: 1
                    height: index % 10 === 0 ? 9 : index % 5 === 0 ? 6 : 4
                    color: at <= seek.frac ? Theme.paper : seek.hoverFrac >= 0 && at <= seek.hoverFrac ? Theme.faint : Theme.ghost
                }
            }

            Rectangle {
                x: seek.frac * (ruler.width - 2)
                y: -3
                width: 2
                height: ruler.height + 3
                color: Theme.accent
                Behavior on x { NumberAnimation { duration: 900; easing.type: Easing.Linear } }
            }
        }

        Mono {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            text: root.fmt(seek.hoverFrac >= 0 ? seek.hoverFrac * root.length : root.position)
            color: seek.hoverFrac >= 0 ? Theme.accent : Theme.mute
            caps: false
        }
        Mono {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            text: root.length > 0 ? root.fmt(root.length) : "--:--"
            color: Theme.faint
            caps: false
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            enabled: root.canSeek
            cursorShape: Qt.PointingHandCursor
            onPositionChanged: mouse => seek.hoverFrac = Math.max(0, Math.min(1, mouse.x / width))
            onExited: seek.hoverFrac = -1
            onClicked: mouse => {
                const t = Math.max(0, Math.min(1, mouse.x / width)) * root.length;
                root.player.position = t;
                root.position = t;
            }
        }
    }

    component Volume: RowLayout {
        id: vol

        readonly property var sink: Pipewire.defaultAudioSink
        readonly property bool ready: !!sink && !!sink.audio
        spacing: 4

        PwObjectTracker {
            objects: vol.sink ? [vol.sink] : []
        }

        TickButton {
            implicitWidth: 22
            glyph: String.fromCodePoint(vol.ready && vol.sink.audio.muted ? 0xF0581 : 0xF057E)
            glyphSize: 12
            onClicked: if (vol.ready) vol.sink.audio.muted = !vol.sink.audio.muted
        }
        StippleSlider {
            Layout.fillWidth: true
            value: vol.ready ? vol.sink.audio.volume : 0
            opacity: vol.ready && vol.sink.audio.muted ? 0.4 : 1
            onMoved: v => { if (vol.ready) vol.sink.audio.volume = v; }
        }
    }
}
