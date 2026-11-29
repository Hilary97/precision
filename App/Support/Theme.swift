import SwiftUI

/// The palette. A dark, calm board so the only colourful things on screen are the
/// characters the player got right and the key that is waiting for a press.
enum Theme {
    static let background = Color(red: 0.043, green: 0.055, blue: 0.075)
    static let surface = Color(red: 0.078, green: 0.098, blue: 0.129)
    static let surfaceRaised = Color(red: 0.11, green: 0.137, blue: 0.176)

    static let accent = Color(red: 0.369, green: 0.902, blue: 0.659)
    static let hint = Color(red: 0.369, green: 0.902, blue: 0.659)
    static let error = Color(red: 1.0, green: 0.42, blue: 0.42)
    static let warning = Color(red: 1.0, green: 0.82, blue: 0.4)

    static let primaryText = Color.white
    static let secondaryText = Color.white.opacity(0.55)
    static let pendingText = Color.white.opacity(0.28)

    static let keyboardBackground = Color(red: 0.086, green: 0.106, blue: 0.137)
    static let key = Color(white: 0.24)
    static let keyPressed = Color(white: 0.44)
    static let specialKey = Color(white: 0.14)
    static let specialKeyPressed = Color(white: 0.33)
    static let popupBackground = Color(white: 0.3)

    static func keyLabel(isSpecial: Bool) -> Color {
        isSpecial ? Color.white.opacity(0.82) : Color.white
    }
}
