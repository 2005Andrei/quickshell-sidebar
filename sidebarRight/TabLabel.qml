import QtQuick

Item {
    id: tabLabel

    property string label: ""
    property int count: 0
    property bool selected: false
    property color textColor: "white"
    property color unselectedColor: "#8f90a6"
    property int lastCount: 0

    function badgePoint(target) {
        return labelText.mapToItem(target, labelText.width + 18, labelText.height / 2);
    }

    implicitHeight: 30
    Component.onCompleted: lastCount = count
    onCountChanged: {
        if (count > lastCount)
            bump.restart();

        lastCount = count;
    }

    Row {
        anchors.centerIn: parent
        spacing: 8

        Text {
            id: labelText

            anchors.verticalCenter: parent.verticalCenter
            text: tabLabel.label
            color: tabLabel.selected ? tabLabel.textColor : tabLabel.unselectedColor
            font.pixelSize: 16

            Behavior on color {
                ColorAnimation {
                    duration: 100
                }

            }

        }

        Rectangle {
            id: badge

            anchors.verticalCenter: parent.verticalCenter
            visible: tabLabel.count > 0
            implicitWidth: Math.max(20, countText.implicitWidth + 10)
            implicitHeight: 18
            radius: 9
            color: tabLabel.selected ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.08)

            Text {
                id: countText

                anchors.centerIn: parent
                text: tabLabel.count
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: tabLabel.selected ? tabLabel.textColor : tabLabel.unselectedColor
            }

            Rectangle {
                id: badgeGlow

                anchors.fill: parent
                radius: parent.radius
                color: "#5d5fef"
                opacity: 0
                z: -1
            }

            SequentialAnimation {
                id: bump

                ParallelAnimation {
                    NumberAnimation {
                        target: badge
                        property: "scale"
                        to: 1.45
                        duration: 120
                        easing.type: Easing.OutQuad
                    }

                    NumberAnimation {
                        target: badgeGlow
                        property: "opacity"
                        to: 1
                        duration: 120
                    }

                }

                ParallelAnimation {
                    NumberAnimation {
                        target: badge
                        property: "scale"
                        to: 1
                        duration: 380
                        easing.type: Easing.OutBack
                        easing.overshoot: 3
                    }

                    NumberAnimation {
                        target: badgeGlow
                        property: "opacity"
                        to: 0
                        duration: 600
                    }

                }

            }

            Behavior on color {
                ColorAnimation {
                    duration: 150
                }

            }

        }

    }

}
