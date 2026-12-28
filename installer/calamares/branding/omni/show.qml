/* Omni OS — Calamares Slideshow */

import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15

Rectangle {
    id: root
    color: "#0d0d0f"
    
    property int currentSlide: 0
    
    // Slides data
    readonly property var slides: [
        {
            title: "Welcome to Omni OS",
            description: "A modern, privacy-focused desktop operating system with built-in AI assistance.",
            icon: "👋"
        },
        {
            title: "Beautiful Design",
            description: "Clean, macOS-inspired interface with dark theme and smooth animations.",
            icon: "🎨"
        },
        {
            title: "AI-Powered",
            description: "Built-in AI assistant helps you work faster with natural language commands.",
            icon: "🤖"
        },
        {
            title: "Privacy First",
            description: "Your data stays on your device. No telemetry, no tracking.",
            icon: "🔒"
        },
        {
            title: "Ready to Use",
            description: "Comes with essential apps: browser, office suite, media player, and more.",
            icon: "📦"
        },
        {
            title: "Let's Get Started",
            description: "Install Omni OS to your computer in just a few minutes.",
            icon: "🚀"
        }
    ]
    
    RowLayout {
        anchors.fill: parent
        anchors.margins: 40
        spacing: 40
        
        // Left side - Slide content
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop
            spacing: 30
            
            // Icon
            Text {
                text: slides[currentSlide].icon
                font.pixelSize: 64
                horizontalAlignment: Text.AlignHCenter
            }
            
            // Title
            Text {
                text: slides[currentSlide].title
                font.pixelSize: 28
                font.bold: true
                color: "#ffffff"
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }
            
            // Description
            Text {
                text: slides[currentSlide].description
                font.pixelSize: 16
                color: "#a0a0b0"
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                Layout.maximumWidth: 400
            }
            
            Item { Layout.fillHeight: true }
            
            // Progress indicators
            RowLayout {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8
                
                Repeater {
                    model: slides.length
                    delegate: Rectangle {
                        width: currentSlide === index ? 24 : 8
                        height: 8
                        radius: 4
                        color: currentSlide === index ? "#5b8dee" : "#2a2a30"
                        
                        Behavior on width {
                            NumberAnimation { duration: 200 }
                        }
                        
                        Behavior on color {
                            ColorAnimation { duration: 200 }
                        }
                    }
                }
            }
        }
        
        // Right side - Preview/illustration
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 12
            color: "#1a1a20"
            border.color: "#2a2a30"
            border.width: 1
            
            // Animated gradient background
            LinearGradient {
                anchors.fill: parent
                start: Qt.point(0, 0)
                end: Qt.point(parent.width, parent.height)
                
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#1a1a20" }
                    GradientStop { position: 0.5; color: "#252530" }
                    GradientStop { position: 1.0; color: "#1a1a20" }
                }
            }
            
            // Slide-specific illustration
            Item {
                anchors.centerIn: parent
                width: 200
                height: 200
                
                // Dynamic content based on current slide
                Text {
                    anchors.centerIn: parent
                    text: slides[currentSlide].icon
                    font.pixelSize: 120
                    opacity: 0.8
                }
            }
        }
    }
    
    // Auto-advance timer
    Timer {
        interval: 5000
        running: true
        repeat: true
        onTriggered: {
            currentSlide = (currentSlide + 1) % slides.length
        }
    }
}
