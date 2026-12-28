/*
 * Omni OS — Password Input Component
 */

import QtQuick 2.15
import QtQuick.Controls 2.15

Item {
    id: root

    property string fontFamily:  "Inter"
    property color  accentColor: "#5b8dee"
    property color  borderColor: "#1e1e2a"
    property color  textColor:   "#ffffff"
    property color  bgColor:     "#0d0d12"

    // Expose text and clear() for parent
    property alias text: input.text
    signal accepted()
    function clear()         { input.clear() }
    function forceActiveFocus() { input.forceActiveFocus() }

    height: 48

    Rectangle {
        id: fieldBg
        anchors.fill: parent
        radius:       10
        color:        root.bgColor
        border.color: input.activeFocus ? root.accentColor : root.borderColor
        border.width: 1

        Behavior on border.color { ColorAnimation { duration: 150 } }

        // Lock icon
        Text {
            id:               lockIcon
            anchors.left:     parent.left
            anchors.leftMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            text:             "⬤"
            font.pixelSize:   8
            color:            input.activeFocus ? root.accentColor : "#404050"
            Behavior on color { ColorAnimation { duration: 150 } }
        }

        TextField {
            id:              input
            anchors.left:    lockIcon.right
            anchors.right:   revealButton.left
            anchors.leftMargin:  10
            anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            height:          parent.height

            echoMode:        revealButton.revealed
                             ? TextInput.Normal
                             : TextInput.Password
            placeholderText: "Password"
            font.family:     root.fontFamily
            font.pixelSize:  15
            color:           root.textColor
            selectedTextColor: "#ffffff"
            selectionColor:  root.accentColor

            background: Rectangle { color: "transparent" }

            Keys.onReturnPressed: root.accepted()
            Keys.onEnterPressed:  root.accepted()
        }

        // Reveal / hide password toggle
        Item {
            id:               revealButton
            property bool revealed: false
            anchors.right:    parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            width:            24
            height:           24

            Text {
                anchors.centerIn: parent
                text:         revealButton.revealed ? "◑" : "◐"
                font.pixelSize: 14
                color:        "#404050"
            }

            MouseArea {
                anchors.fill: parent
                cursorShape:  Qt.PointingHandCursor
                onClicked:    revealButton.revealed = !revealButton.revealed
            }
        }
    }
}
