pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls


Rectangle {
    id: root
    implicitWidth: parent.width
    radius: 15
    Layout.margins: 5
    color: Qt.rgba(0, 0, 0, 0.9)

    FileView {
        id: jsonFile
        path: "/home/andrei/.cache/.weather_cache"

        watchChanges: true
        onFileChanged: this.reload()

        onAdapterUpdated: writeAdapter()

        printErrors: true
        blockLoading: true
    }

    property var jsonData: JSON.parse(jsonFile.text())
    property string location: jsonData["location"]
    property string temp: jsonData["temp"]
    property string feels: jsonData["feels"]
    property string rain: jsonData["rain"]
    property string precipitation: jsonData["precipitation"]
    property string high: jsonData["high"]
    property string low: jsonData["low"]
    property string icon: jsonData["icon"]
    property string description: jsonData["description"] ?? ""

    // "-3.00" -> "-3", "-0.00" -> "0"
    function deg(v) {
        let n = Math.round(parseFloat(v));
        if (isNaN(n))
            return "--";
        return (n === 0 ? 0 : n) + "℃";
    }

    ColumnLayout {
        anchors.fill: parent


        SwipeView {
            id: time

            Layout.fillWidth: true
            Layout.fillHeight: true
     
            currentIndex: 0

            Item {
                id: weather
                
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 22
                    spacing: 0

                    ColumnLayout {
                        spacing: 2

                        RowLayout {
                            spacing: 10

                            Text {
                                id: weatherIcon
                                font.family: "Weather Icons"
                                font.pixelSize: 34
                                color: "#89dceb"
                                text: root.icon
                                y: 0

                                SequentialAnimation on y {
                                    running: true
                                    loops: Animation.Infinite
                                    NumberAnimation {
                                        to: -4
                                        duration: 2500
                                        easing.type: Easing.InOutSine
                                    }
                                    NumberAnimation {
                                        to: 0
                                        duration: 2500
                                        easing.type: Easing.InOutSine
                                    }
                                }
                            }

                            ColumnLayout {
                                spacing: -2

                                Text {
                                    text: root.deg(root.temp)
                                    font.pixelSize: 26
                                    font.weight: Font.DemiBold
                                    color: "#cdd6f4"
                                }

                                Text {
                                    leftPadding: -5
                                    text: root.description ? root.location + "  \u00b7  " + root.description : root.location
                                    font.pixelSize: 13
                                    font.weight: Font.Light
                                    color: "#a6adc8"
                                }
                            }
                        }
                }

                // Item {
                //     Layout.fillWidth: true
                // }

                ColumnLayout {
                    spacing: 8
                    Layout.alignment: Qt.AlignVCenter | Qt.AlignRight

                    Text {
                        Layout.alignment: Qt.AlignRight
                        text: "Feels like " + root.deg(root.feels)
                        font.pixelSize: 13
                        font.weight: Font.Medium
                        color: "#a6adc8"
                    }

                    RowLayout {
                        spacing: 12
                        Layout.alignment: Qt.AlignRight

                        RowLayout {
                            spacing: 5
                            Text {
                                text: ""
                                font.pixelSize: 12
                                color: "#89b4fa"
                            }
                            Text {
                                text: root.deg(root.low)
                                font.pixelSize: 13
                                font.weight: Font.Medium
                                color: "#cdd6f4"
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: 12
                            color: "#45475a"
                        }

                        RowLayout {
                            spacing: 5
                            Text {
                                text: ""
                                font.pixelSize: 12
                                color: "#f38ba8"
                            }
                            Text {
                                text: root.deg(root.high)
                                font.pixelSize: 13
                                font.weight: Font.Medium
                                color: "#cdd6f4"
                            }
                        }

                        // Rectangle {
                        //     Layout.preferredWidth: 1
                        //     Layout.preferredHeight: 12
                        //     color: "#45475a"
                        // }

                        // RowLayout {
                        //     spacing: 5
                        //     Text {
                        //         text: ""
                        //         font.pixelSize: 12
                        //         color: "#94e2d5"
                        //     }
                        //     Text {
                        //         text: (parseInt(root.precipitation) < parseInt(root.rain)) ? root.precipitation + "%" : root.rain + "%"
                        //         font.pixelSize: 13
                        //         font.weight: Font.Medium
                        //         color: "#cdd6f4"
                        //     }
                        // }
                        }
                    }
                }
            }

            Item {
                id: secondPage

                // Add/remove cities here; tz is any name from /usr/share/zoneinfo
                property var zones: [
                    { city: "New York", tz: "America/New_York" },
                    { city: "Bangkok", tz: "Asia/Bangkok" },
                    { city: "Frankfurt", tz: "Europe/Berlin" }
                ]
                property var offsets: ({}) // tz -> minutes east of UTC
                property date now: new Date()
                readonly property int localOffset: -now.getTimezoneOffset()

                function pad(n) {
                    return n.toString().padStart(2, '0');
                }

                function timeAt(offsetMin) {
                    if (offsetMin === undefined)
                        return "--:--:--";
                    const d = new Date(now.getTime() + offsetMin * 60000);
                    return pad(d.getUTCHours()) + ":" + pad(d.getUTCMinutes()) + ":" + pad(d.getUTCSeconds());
                }

                // "-7h", "+5.5h · tomorrow"
                function relative(offsetMin) {
                    if (offsetMin === undefined)
                        return "";
                    const diff = (offsetMin - localOffset) / 60;
                    let s = diff === 0 ? "same time" : (diff > 0 ? "+" : "−") + Math.abs(diff) + "h";
                    const there = new Date(now.getTime() + offsetMin * 60000).getUTCDate();
                    const here = new Date(now.getTime() + localOffset * 60000).getUTCDate();
                    if (there !== here)
                        s += diff > 0 ? " · tomorrow" : " · yesterday";
                    return s;
                }

                Timer {
                    interval: 1000
                    running: true
                    repeat: true
                    onTriggered: secondPage.now = new Date()
                }

                // UTC offsets only change with DST, so ask `date` for them every 30 minutes
                Timer {
                    interval: 30 * 60 * 1000
                    running: true
                    repeat: true
                    onTriggered: tzProcess.running = true
                }

                Process {
                    id: tzProcess
                    running: true
                    command: ["bash", "-c", "for z in \"$@\"; do echo \"$z $(TZ=$z date +%z)\"; done", "tz"].concat(secondPage.zones.map(z => z.tz))

                    stdout: SplitParser {
                        onRead: data => {
                            const m = data.trim().match(/^(\S+) ([+-])(\d\d)(\d\d)$/);
                            if (!m)
                                return;
                            let o = Object.assign({}, secondPage.offsets);
                            o[m[1]] = (m[2] === "-" ? -1 : 1) * (parseInt(m[3]) * 60 + parseInt(m[4]));
                            secondPage.offsets = o;
                        }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    color: "transparent"

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12 
                        spacing: 6 

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.bottomMargin: 4 
                            spacing: 8

                            Text {
                                text: "" 
                                font.pixelSize: 13
                                color: "#89b4fa" 
                            }
                            Text {
                                text: "World Clock"
                                font.pixelSize: 12
                                font.weight: Font.Bold
                                font.capitalization: Font.AllUppercase
                                color: "#a6adc8"
                                Layout.fillWidth: true
                            }
                        }

                        ClockRow {
                            city: "Local"
                            time: secondPage.timeAt(secondPage.localOffset)
                            showDivider: secondPage.zones.length > 0
                        }

                        Repeater {
                            model: secondPage.zones

                            ClockRow {
                                required property var modelData
                                required property int index
                                city: modelData.city
                                time: secondPage.timeAt(secondPage.offsets[modelData.tz])
                                note: secondPage.relative(secondPage.offsets[modelData.tz])
                                showDivider: index < secondPage.zones.length - 1
                            }
                        }
                    }
                }

                component ClockRow: Item {
                    id: row
                    property string city: ""
                    property string time: "--:--:--"
                    property string note: ""
                    property bool showDivider: true

                    Layout.fillWidth: true
                    Layout.preferredHeight: 22 

                    RowLayout {
                        anchors.fill: parent
                        spacing: 5

                        Text {
                            text: row.city
                            font.pixelSize: 14
                            font.weight: Font.Medium
                            color: "#cdd6f4"
                        }

                        Text {
                            text: row.note
                            visible: row.note !== ""
                            font.pixelSize: 11
                            color: "#6c7086"
                            Layout.leftMargin: 4
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        Text {
                            text: row.time
                            font.pixelSize: 14
                            font.weight: Font.Bold
                            font.family: "monospace"
                            color: "#89b4fa"
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        }
                    }

                    Rectangle {
                        visible: row.showDivider
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 1
                        color: "#313244"
                    }
                }
            }


        }

            


        // page dots: pill-shaped, click one to jump to that page
        Row {
            id: indicator
            spacing: 6

            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: 10

            Repeater {
                model: time.count

                delegate: Rectangle {
                    id: dot
                    required property int index
                    readonly property bool active: index === time.currentIndex

                    width: active ? 16 : 6
                    height: 6
                    radius: 3
                    color: active ? "#5d5fef" : "#45475a"

                    Behavior on width {
                        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                    }
                    Behavior on color {
                        ColorAnimation { duration: 220 }
                    }

                    TapHandler {
                        onTapped: time.currentIndex = dot.index
                    }
                    HoverHandler {
                        cursorShape: Qt.PointingHandCursor
                    }
                }
            }
        }
    }
}
