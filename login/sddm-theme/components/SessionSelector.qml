/*
 * Omni OS — Session Selector Component
 * Shows a minimal dropdown for choosing desktop session (Plasma, Wayland, etc.)
 */

import QtQuick 2.15
import QtQuick.Controls 2.15

Item {
    id: root

    property var    model
    property string fontFamily:  "Inter"
    property color  textColor:   "#808090"
    property color  accentColor: "#5b8dee"
    property color  borderColor: "#1e1e2a"

    // Expose current selection index
    property alias currentIndex: combo.currentIndex

    width:  combo.width
    height: combo.height

    ComboBox {
        id:    combo
        model: root.model

        contentItem: Text {
            text:            combo.displayText
            font.family:     root.fontFamily
            font.pixelSize:  13
            color:           root.textColor
            verticalAlignment: Text.AlignVCenter
            leftPadding:     8
        }

        background: Rectangle {
            color:        "transparent"
            radius:       8
            border.color: combo.popup.visible ? root.accentColor : root.borderColor
            border.width: 1
        }

        indicator: Text {
            anchors.right:          parent.right
            anchors.rightMargin:    10
            anchors.verticalCenter: parent.verticalCenter
            text:    "⌄"
            color:   root.textColor
            font.pixelSize: 11
        }

        popup: Popup {
            y:       combo.height + 4
            width:   combo.width
            padding: 4

            background: Rectangle {
                color:        "#16161f"
                radius:       10
                border.color: root.borderColor
                border.width: 1
            }

            contentItem: ListView {
                clip:         true
                model:        combo.popup.visible ? combo.delegateModel : null
                implicitHeight: contentHeight
                ScrollIndicator.vertical: ScrollIndicator {}
            }
        }

        delegate: ItemDelegate {
            width:  combo.width - 8
            height: 36

            contentItem: Text {
                text:            modelData || model.name || ""
                font.family:     root.fontFamily
                font.pixelSize:  13
                color:           highlighted ? "#ffffff" : root.textColor
                verticalAlignment: Text.AlignVCenter
                leftPadding:     8
            }

            highlighted: combo.highlightedIndex === index

            background: Rectangle {
                radius: 7
                color:  highlighted
                        ? Qt.rgba(
                            parseInt(root.accentColor.toString().slice(1,3), 16) / 255,
                            parseInt(root.accentColor.toString().slice(3,5), 16) / 255,
                            parseInt(root.accentColor.toString().slice(5,7), 16) / 255,
                            0.2)
                        : "transparent"
            }
        }
    }
}
