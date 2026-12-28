/*
 * Omni OS — SDDM Login Screen
 * Clean, dark, macOS-inspired
 */

import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import QtGraphicalEffects 1.15
import SddmComponents 2.0

import "components"

Rectangle {
    id: root

    // ── Theme values ──────────────────────────────────────────────────────

    readonly property color accentColor:    config.accentColor      || "#5b8dee"
    readonly property color bgColor:        config.backgroundColor  || "#0d0d0d"
    readonly property color surfaceColor:   config.surfaceColor     || "#111118"
    readonly property color borderColor:    config.borderColor      || "#1e1e2a"
    readonly property color textPrimary:    config.textPrimary      || "#ffffff"
    readonly property color textSecondary:  config.textSecondary    || "#808090"
    readonly property string fontFamily:    config.font             || "Inter"

    anchors.fill: parent
    color:        bgColor

    // ── Background ────────────────────────────────────────────────────────

    Image {
        id: bgImage
        anchors.fill: parent
        source:       config.background || ""
        fillMode:     Image.PreserveAspectCrop
        visible:      source != ""

        layer.enabled: loginCard.activeFocus || passwordField.activeFocus
        layer.effect: FastBlur {
            radius: parseInt(config.blurRadius) || 48
        }
    }

    // Dark overlay to ensure readability regardless of background
    Rectangle {
        anchors.fill: parent
        color:        "#000000"
        opacity:      bgImage.visible ? 0.45 : 0.0
    }

    // ── Keyboard / session models ─────────────────────────────────────────

    KeyboardModel  { id: keyboard }
    SessionModel   { id: sessionModel }
    UserModel      { id: userModel }

    // ── Clock (top-center) ────────────────────────────────────────────────

    Clock {
        id: clockWidget
        anchors.top:              parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.topMargin:        52
        fontFamily:               root.fontFamily
        textPrimary:              root.textPrimary
        textSecondary:            root.textSecondary
        showDate:                 config.showDate === "true"
        clockFormat:              config.clockFormat || "h:mm AP"
        dateFormat:               config.dateFormat  || "dddd, MMMM d"
    }

    // ── Central login card ────────────────────────────────────────────────

    Rectangle {
        id: loginCard
        anchors.centerIn: parent
        width:            360
        height:           childrenRect.height + 48
        radius:           20
        color:            Qt.rgba(
                              parseInt(root.surfaceColor.toString().slice(1,3), 16) / 255,
                              parseInt(root.surfaceColor.toString().slice(3,5), 16) / 255,
                              parseInt(root.surfaceColor.toString().slice(5,7), 16) / 255,
                              0.85
                          )

        // Subtle border
        Rectangle {
            anchors.fill: parent
            radius:       parent.radius
            color:        "transparent"
            border.color: root.borderColor
            border.width: 1
        }

        // Glass blur behind card
        layer.enabled: true
        layer.effect: DropShadow {
            transparentBorder: true
            horizontalOffset:  0
            verticalOffset:    24
            radius:            40
            samples:           81
            color:             "#60000000"
        }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top:              parent.top
            anchors.topMargin:        40
            width:                    parent.width - 64
            spacing:                  0

            // ── Avatar ──────────────────────────────────────────────────

            UserDelegate {
                id:                       userDelegate
                anchors.horizontalCenter: parent.horizontalCenter
                userName:                 userList.currentItem
                    ? userList.currentItem.name
                    : userModel.lastUser
                avatarPath:               userList.currentItem
                    ? userList.currentItem.icon
                    : ""
                avatarSize:               parseInt(config.avatarSize) || 88
                accentColor:              root.accentColor
                fontFamily:               root.fontFamily
                textPrimary:              root.textPrimary
                textSecondary:            root.textSecondary
            }

            Item { width: 1; height: 24 }

            // ── Password field ──────────────────────────────────────────

            PasswordField {
                id:          passwordField
                width:       parent.width
                fontFamily:  root.fontFamily
                accentColor: root.accentColor
                borderColor: root.borderColor
                textColor:   root.textPrimary
                bgColor:     "#0d0d12"

                onAccepted: root.doLogin()
            }

            Item { width: 1; height: 12 }

            // Auth error message
            Text {
                id:                  errorText
                width:               parent.width
                text:                sddm.lastError || ""
                color:               "#e05c5c"
                font.family:         root.fontFamily
                font.pixelSize:      13
                horizontalAlignment: Text.AlignHCenter
                visible:             text !== ""
                wrapMode:            Text.WordWrap
            }

            Item { width: 1; height: errorText.visible ? 8 : 0 }

            // ── Login button ────────────────────────────────────────────

            Rectangle {
                id:           loginButton
                width:        parent.width
                height:       44
                radius:       10
                color:        loginMouseArea.pressed
                              ? Qt.darker(root.accentColor, 1.15)
                              : loginMouseArea.containsMouse
                                ? Qt.lighter(root.accentColor, 1.08)
                                : root.accentColor

                Behavior on color { ColorAnimation { duration: 120 } }

                Text {
                    anchors.centerIn: parent
                    text:             "Sign In"
                    color:            "#ffffff"
                    font.family:      root.fontFamily
                    font.pixelSize:   15
                    font.weight:      Font.SemiBold
                }

                MouseArea {
                    id:          loginMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape:  Qt.PointingHandCursor
                    onClicked:   root.doLogin()
                }
            }

            Item { width: 1; height: 24 }

            // ── Session selector ────────────────────────────────────────

            SessionSelector {
                anchors.horizontalCenter: parent.horizontalCenter
                visible:      config.showSessions === "true" && sessionModel.count > 1
                model:        sessionModel
                fontFamily:   root.fontFamily
                textColor:    root.textSecondary
                accentColor:  root.accentColor
                borderColor:  root.borderColor
            }

            Item { width: 1; height: 8 }
        }
    }

    // ── User list (dots, for multi-user) ──────────────────────────────────

    ListView {
        id: userList
        anchors.bottom:           loginCard.top
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottomMargin:     24
        width:                    userModel.count * 52
        height:                   52
        orientation:              ListView.Horizontal
        spacing:                  8
        model:                    userModel
        currentIndex:             model.lastIndex
        visible:                  userModel.count > 1

        delegate: Item {
            property string name: model.name
            property string icon: model.icon
            width:  44
            height: 44

            Rectangle {
                anchors.fill:  parent
                radius:        22
                color:         ListView.isCurrentItem
                               ? root.accentColor
                               : root.surfaceColor
                border.color:  root.borderColor
                border.width:  1

                Text {
                    anchors.centerIn: parent
                    text:             model.name.charAt(0).toUpperCase()
                    color:            "#ffffff"
                    font.pixelSize:   18
                    font.weight:      Font.SemiBold
                    font.family:      root.fontFamily
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked:    userList.currentIndex = index
            }
        }
    }

    // ── Power buttons (bottom-right) ──────────────────────────────────────

    Row {
        anchors.bottom:  parent.bottom
        anchors.right:   parent.right
        anchors.margins: 32
        spacing:         12

        PowerButton {
            visible:     config.showSuspendButton === "true"
            iconText:    "⏾"
            tooltip:     "Suspend"
            fontFamily:  root.fontFamily
            accentColor: root.accentColor
            borderColor: root.borderColor
            onClicked:   sddm.suspend()
        }

        PowerButton {
            visible:     config.showRebootButton === "true"
            iconText:    "↺"
            tooltip:     "Restart"
            fontFamily:  root.fontFamily
            accentColor: root.accentColor
            borderColor: root.borderColor
            onClicked:   sddm.reboot()
        }

        PowerButton {
            visible:     config.showPowerButton === "true"
            iconText:    "⏻"
            tooltip:     "Shut Down"
            fontFamily:  root.fontFamily
            accentColor: root.accentColor
            borderColor: root.borderColor
            onClicked:   sddm.powerOff()
        }
    }

    // ── Keyboard layout indicator (bottom-left) ───────────────────────────

    Text {
        anchors.bottom:  parent.bottom
        anchors.left:    parent.left
        anchors.margins: 32
        text:            keyboard.currentLayout ? keyboard.currentLayout.shortName : ""
        color:           root.textSecondary
        font.family:     root.fontFamily
        font.pixelSize:  13
    }

    // ── Auth logic ────────────────────────────────────────────────────────

    function doLogin() {
        if (passwordField.text === "") return

        var user    = userList.currentItem ? userList.currentItem.name : userModel.lastUser
        var session = sessionModel.data(sessionModel.index(sessionSelector.currentIndex, 0),
                                        Qt.UserRole + 1) || ""

        sddm.login(user, passwordField.text, sessionSelector.currentIndex)
        passwordField.text = ""
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            passwordField.clear()
            passwordField.forceActiveFocus()
            shakeAnimation.start()
        }
    }

    // Shake loginCard on failed auth
    SequentialAnimation {
        id: shakeAnimation

        property int delta: 10

        NumberAnimation { target: loginCard; property: "x"; to: loginCard.x - shakeAnimation.delta; duration: 40 }
        NumberAnimation { target: loginCard; property: "x"; to: loginCard.x + shakeAnimation.delta * 2; duration: 80 }
        NumberAnimation { target: loginCard; property: "x"; to: loginCard.x - shakeAnimation.delta * 2; duration: 80 }
        NumberAnimation { target: loginCard; property: "x"; to: loginCard.x + shakeAnimation.delta; duration: 40 }
        NumberAnimation { target: loginCard; property: "x"; to: loginCard.x; duration: 40 }
    }

    // Focus password field on load
    Component.onCompleted: passwordField.forceActiveFocus()
}
