/*
 * Omni OS — Power / Action Button Component
 */

import QtQuick 2.15
import QtQuick.Controls 2.15

Item {
    id: root

    property string iconText:   ""
    property string tooltip:    ""
    property string fontFamily: "Inter"
    property color  accentColor: "#5b8dee"
    property color  borderColor: "#1e1e2a"

    signal clicked()

    width:  40
    height: 40

    Rectangle {
        anchors.fill: parent
        radius:       20
        color:        area.pressed
                      ? Qt.rgba(1, 1, 1, 0.12)
                      : area.containsMouse
                        ? Qt.rgba(1, 1, 1, 0.07)
                        : Qt.rgba(1, 1, 1, 0.04)
        border.color: root.borderColor
        border.width: 1

        Behavior on color { ColorAnimation { duration: 120 } }

        Text {
            anchors.centerIn: parent
            text:             root.iconText
            font.pixelSize:   16
            color:            area.containsMouse ? "#ffffff" : "#808090"

            Behavior on color { ColorAnimation { duration: 120 } }
        }
    }

    // Tooltip
    Rectangle {
        anchors.bottom:           parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottomMargin:     8
        visible:                  area.containsMouse
        width:                    tipText.width + 16
        height:                   28
        radius:                   6
        color:                    "#1e1e2a"
        border.color:             root.borderColor
        border.width:             1

        Text {
            id:              tipText
            anchors.centerIn: parent
            text:            root.tooltip
            font.family:     root.fontFamily
            font.pixelSize:  12
            color:           "#e8e8f0"
        }
    }

    MouseArea {
        id:           area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape:  Qt.PointingHandCursor
        onClicked:    root.clicked()
    }
}
