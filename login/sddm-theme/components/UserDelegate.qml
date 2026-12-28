/*
 * Omni OS — User Avatar + Name Component
 */

import QtQuick 2.15

Column {
    id: root

    property string userName:      ""
    property string avatarPath:    ""
    property int    avatarSize:    88
    property string fontFamily:    "Inter"
    property color  accentColor:   "#5b8dee"
    property color  textPrimary:   "#ffffff"
    property color  textSecondary: "#808090"

    spacing: 14

    // Avatar
    Rectangle {
        id:            avatarContainer
        anchors.horizontalCenter: parent.horizontalCenter
        width:         root.avatarSize
        height:        root.avatarSize
        radius:        root.avatarSize / 2
        color:         "#1e1e2a"
        border.color:  root.accentColor
        border.width:  2
        clip:          true

        // Photo avatar
        Image {
            id:          avatarImage
            anchors.fill: parent
            source:      root.avatarPath || ""
            fillMode:    Image.PreserveAspectCrop
            visible:     status === Image.Ready
        }

        // Fallback: initial letter
        Text {
            anchors.centerIn: parent
            visible:     !avatarImage.visible
            text:        root.userName ? root.userName.charAt(0).toUpperCase() : "?"
            font.family: root.fontFamily
            font.pixelSize: Math.round(root.avatarSize * 0.4)
            font.weight: Font.SemiBold
            color:       "#ffffff"
        }
    }

    // User name
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text:            root.userName || ""
        font.family:     root.fontFamily
        font.pixelSize:  17
        font.weight:     Font.SemiBold
        color:           root.textPrimary
    }
}
