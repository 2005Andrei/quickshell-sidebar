import QtQuick

// Tab title with a small count pill (hidden when count is 0), used by CenterGroup
Item {
    id: tabLabel

    property string label: ""
    property int count: 0
    property bool selected: false
    property color textColor: "white"
    property color unselectedColor: "#8f90a6"

    implicitHeight: 30

    Row {
        anchors.centerIn: parent
        spacing: 8

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: tabLabel.label
            color: tabLabel.selected ? tabLabel.textColor : tabLabel.unselectedColor
            font.pixelSize: 16

            Behavior on color {
                ColorAnimation { duration: 100 }
            }
        }

        Rectangle {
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

            Behavior on color {
                ColorAnimation { duration: 150 }
            }
        }
    }
}
