/*
 * Omni OS — Login Clock Component
 */

import QtQuick 2.15

Column {
    id: root

    property string fontFamily:    "Inter"
    property color  textPrimary:   "#ffffff"
    property color  textSecondary: "#808090"
    property bool   showDate:      true
    property string clockFormat:   "h:mm AP"
    property string dateFormat:    "dddd, MMMM d"

    spacing: 4

    // Updates every second
    Timer {
        interval: 1000
        repeat:   true
        running:  true
        triggeredOnStart: true
        onTriggered: {
            var now   = new Date()
            timeText.text = Qt.formatTime(now, root.clockFormat)
            dateText.text = Qt.formatDate(now, root.dateFormat)
        }
    }

    Text {
        id:                  timeText
        anchors.horizontalCenter: parent.horizontalCenter
        font.family:         root.fontFamily
        font.pixelSize:      64
        font.weight:         Font.Light
        color:               root.textPrimary
        letterSpacing:       -1
    }

    Text {
        id:                  dateText
        anchors.horizontalCenter: parent.horizontalCenter
        visible:             root.showDate
        font.family:         root.fontFamily
        font.pixelSize:      15
        font.weight:         Font.Normal
        color:               root.textSecondary
        letterSpacing:       0.2
    }
}
