pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."
import "../components"

// The second page of the player card: search Spotify, click a song to play it
// in the Spotify app. Results come from scripts/spotifyUtil/spotify_search.py,
// which needs a client id/secret in ~/.config/sidebar/spotify.json. Without
// one, Enter opens the search in the Spotify app instead.
Item {
    id: page

    property bool active: false
    // Spotify's MPRIS player, if the app is running
    property var spotify: null

    property var results: []
    // idle | searching | done | empty | setup | error
    property string state_: "idle"
    property string error: ""
    property string lastQuery: ""
    property bool hasCredentials: false

    readonly property string script: Quickshell.shellDir + "/scripts/spotifyUtil/spotify_search.py"
    readonly property string credentialsPath: Quickshell.env("HOME") + "/.config/sidebar/spotify.json"

    signal back()
    signal played()

    function focusField() {
        field.forceActiveFocus();
        field.selectAll();
    }

    function releaseField() {
        if (field.activeFocus)
            page.parent.forceActiveFocus();
    }

    function run(query) {
        query = query.trim();
        if (!query) {
            results = [];
            state_ = "idle";
            return;
        }
        if (!hasCredentials) {
            state_ = "setup";
            return;
        }
        if (query === lastQuery && state_ === "done")
            return;
        lastQuery = query;
        state_ = "searching";
        searcher.running = false;
        searcher.command = ["python3", script, query];
        searcher.running = true;
    }

    function openUri(uri) {
        if (spotify)
            Quickshell.execDetached(["playerctl", "-p", "spotify", "open", uri]);
        else
            Quickshell.execDetached(["spotify", "--uri=" + uri]);
    }

    function play(item) {
        openUri(item.uri);
        nowPlaying = item.uri;
        played();
    }

    // Enter with no results to pick from: hand the query to the Spotify app
    function searchInApp() {
        const q = field.text.trim();
        if (!q)
            return;
        openUri("spotify:search:" + encodeURIComponent(q));
        played();
    }

    function fmt(s) {
        return Math.floor(s / 60) + ":" + Theme.pad2(s % 60);
    }

    property string nowPlaying: ""

    FileView {
        path: page.credentialsPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const c = JSON.parse(text());
                page.hasCredentials = !!(c.client_id && c.client_secret);
            } catch (e) {
                page.hasCredentials = false;
            }
        }
        onLoadFailed: page.hasCredentials = false
    }

    Process {
        id: searcher
        stdout: StdioCollector {
            onStreamFinished: {
                let data;
                try {
                    data = JSON.parse(text);
                } catch (e) {
                    page.state_ = "error";
                    page.error = "bad reply";
                    return;
                }
                if (data.error) {
                    page.state_ = data.error === "no-credentials" ? "setup" : "error";
                    page.error = data.error;
                    page.lastQuery = "";
                    return;
                }
                if ((data.query || "") !== field.text.trim())
                    return;     // typed on since; a newer search is coming
                page.results = data.results || [];
                page.state_ = page.results.length ? "done" : "empty";
                list.positionViewAtBeginning();
            }
        }
    }

    // search as you type, once you pause
    Timer {
        id: debounce
        interval: 450
        onTriggered: page.run(field.text)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.pad
        anchors.topMargin: 12
        anchors.bottomMargin: 12
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Mono {
                text: "Search // Spotify"
                color: Theme.mute
            }
            Item { Layout.fillWidth: true }
            Mono {
                color: page.state_ === "error" ? Theme.bad : Theme.faint
                text: page.state_ === "searching" ? "searching" :
                      page.state_ === "done" ? Theme.pad2(page.results.length) + " found" :
                      page.state_ === "empty" ? "nothing found" :
                      page.state_ === "error" ? page.error :
                      page.state_ === "setup" ? "↵ opens in spotify" : "type to search"
            }
            TickButton {
                glyph: String.fromCodePoint(0xF0141)
                onClicked: page.back()
            }
        }

        // the field
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            radius: Theme.radius
            color: field.activeFocus ? Qt.alpha(Theme.paper, 0.03) : "transparent"
            border.width: 1
            border.color: field.activeFocus ? Theme.lineStrong : Theme.line

            Rectangle {
                width: 2
                height: parent.height
                color: Theme.accent
                opacity: field.activeFocus ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 8
                spacing: 10

                Icon {
                    glyph: String.fromCodePoint(0xF0349)
                    color: field.activeFocus ? Theme.accent : Theme.faint
                }
                TextField {
                    id: field
                    Layout.fillWidth: true
                    background: null
                    padding: 0
                    color: Theme.paper
                    font.family: Theme.sans
                    font.pixelSize: 14
                    placeholderText: "Songs, artists, albums"
                    placeholderTextColor: Theme.faint
                    selectByMouse: true
                    onTextEdited: {
                        if (page.hasCredentials)
                            debounce.restart();
                        else if (text.trim() === "")
                            page.state_ = "idle";
                        else
                            page.state_ = "setup";
                    }
                    onAccepted: {
                        if (!page.hasCredentials)
                            page.searchInApp();
                        else if (page.state_ === "done" && list.currentIndex >= 0)
                            page.play(page.results[list.currentIndex]);
                        else {
                            debounce.stop();
                            page.run(text);
                        }
                    }
                    Keys.onEscapePressed: event => {
                        event.accepted = true;
                        if (text !== "")
                            text = "";
                        else
                            page.back();
                    }
                    Keys.onDownPressed: list.incrementCurrentIndex()
                    Keys.onUpPressed: list.decrementCurrentIndex()
                }
                Icon {
                    visible: field.text !== ""
                    glyph: String.fromCodePoint(0xF0156)
                    color: clearMouse.containsMouse ? Theme.paper : Theme.faint
                    MouseArea {
                        id: clearMouse
                        anchors.fill: parent
                        anchors.margins: -4
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            field.text = "";
                            page.results = [];
                            page.state_ = "idle";
                            page.lastQuery = "";
                            field.forceActiveFocus();
                        }
                    }
                }
            }
        }

        // results, or a word about what is going on
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Column {
                anchors.centerIn: parent
                width: parent.width
                spacing: 6
                visible: page.state_ !== "done"

                Mono {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    color: Theme.ghost
                    font.pixelSize: 11
                    text: page.state_ === "setup" ? "No Spotify app id yet" :
                          page.state_ === "searching" ? "· · ·" :
                          page.state_ === "empty" ? "No songs match" :
                          page.state_ === "error" ? "Couldn't reach Spotify" : "What should play next?"
                }
                Sans {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    color: Theme.faint
                    font.pixelSize: 12
                    text: page.state_ === "setup" ? "Enter opens this search in the Spotify app. For results here, add a client id and secret to ~/.config/sidebar/spotify.json (see the README)." :
                          page.state_ === "error" ? "Check the connection and try again." :
                          page.state_ === "idle" ? "Click a song to play it in Spotify." : ""
                    visible: text !== ""
                }
            }

            ListView {
                id: list
                anchors.fill: parent
                clip: true
                visible: page.state_ === "done"
                model: page.results
                currentIndex: -1
                boundsBehavior: Flickable.StopAtBounds
                spacing: 2
                highlightMoveDuration: 0

                delegate: Rectangle {
                    id: row

                    required property var modelData
                    required property int index
                    readonly property bool lit: rowMouse.containsMouse || ListView.isCurrentItem
                    readonly property bool playing: page.nowPlaying === modelData.uri

                    width: ListView.view.width
                    height: 40
                    radius: Theme.radius
                    color: lit ? Theme.hover : "transparent"

                    Rectangle {
                        width: 2
                        height: parent.height
                        color: Theme.accent
                        opacity: row.lit || row.playing ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 6
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 30
                            Layout.preferredHeight: 30
                            color: Theme.raised
                            Image {
                                anchors.fill: parent
                                source: row.modelData.image
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize.width: 64
                                sourceSize.height: 64
                                opacity: row.lit ? 1 : 0.75
                            }
                        }

                        Column {
                            Layout.fillWidth: true
                            spacing: 1
                            Sans {
                                width: parent.width
                                text: row.modelData.title
                                color: row.playing ? Theme.accent : Theme.paper
                                font.pixelSize: 13
                                elide: Text.ElideRight
                            }
                            Sans {
                                width: parent.width
                                text: row.modelData.artist + "  ·  " + row.modelData.album
                                color: Theme.faint
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                        }

                        Mono {
                            visible: row.modelData.explicit
                            text: "E"
                            color: Theme.faint
                        }
                        Mono {
                            text: page.fmt(row.modelData.duration)
                            color: Theme.faint
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: page.play(row.modelData)
                    }
                }

                ScrollBar.vertical: ScrollBar {
                    policy: ScrollBar.AsNeeded
                    width: 3
                    contentItem: Rectangle { color: Theme.lineStrong }
                }
            }
        }
    }
}
