pragma Singleton
import QtQuick

QtObject {
    // Decenza's default theme
    property color backgroundColor: "#1a1a2e"
    property color surfaceColor: "#303048"
    property color primaryColor: "#4e85f4"
    property color secondaryColor: "#c0c5e3"
    property color textColor: "#ffffff"
    property color textSecondaryColor: "#a0a8b8"
    property color accentColor: "#e94560"
    property color successColor: "#00cc6d"
    property color warningColor: "#ffaa00"
    property color errorColor: "#ff4444"
    property color borderColor: "#3a3a4e"
    property color primaryContrastColor: "#ffffff"

    // Font sizes
    property int headingSize: 28
    property int titleSize: 22
    property int subtitleSize: 16
    property int bodySize: 16
    property int labelSize: 13
    property int valueSize: 48

    // Spacing
    property int spacingSmall: 8
    property int spacingMedium: 16
    property int spacingLarge: 24

    // Radius
    property int cardRadius: 16
}
