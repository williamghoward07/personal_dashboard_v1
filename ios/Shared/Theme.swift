import SwiftUI

/// DESIGN.md's planning workspace colours (app/workspace-ui.css), light and grey dark.
enum Theme {
    static let background = Color(light: 0xF6F5F1, dark: 0x2B2C2F)
    static let card = Color(light: 0xFFFFFF, dark: 0x333438)
    static let well = Color(light: 0xF1F0EB, dark: 0x3C3D42)
    static let text = Color(light: 0x272B28, dark: 0xE6E6E8)
    static let secondary = Color(light: 0x626B62, dark: 0xB6B7BC)
    static let line = Color(light: 0xDDDEDA, dark: 0x46474C)
    static let accent = Color(light: 0x62774F, dark: 0x86A56F)
    /// Filled buttons: always dark enough for white text.
    static let fill = Color(light: 0x26382B, dark: 0x4D6440)
    static let warning = Color(light: 0x9C572E, dark: 0xE39168)
    static let danger = Color(light: 0xB34840, dark: 0xF0948B)

    /// An accent name stored in the database.
    static func named(_ name: String?) -> Color {
        switch name {
        case "mint": accent
        case "blue": Color(light: 0x527B88, dark: 0x6AA0B2)
        case "orange": warning
        case "pink": Color(light: 0x9B5E80, dark: 0xD992B8)
        case "purple": Color(light: 0x8167A4, dark: 0xB9A0DA)
        case "amber": Color(light: 0x8A691F, dark: 0xD9B866)
        case "crimson": Color(light: 0xB34840, dark: 0xE8796F)
        case "teal": Color(light: 0x4E8076, dark: 0x72B8AC)
        default: secondary
        }
    }
    /// A "#rrggbb" stored in the database.
    static func hex(_ value: String) -> Color { Int(value.dropFirst(value.hasPrefix("#") ? 1 : 0), radix: 16).map { Color(light: $0, dark: $0) } ?? accent }
}

extension Color {
    init(light: Int, dark: Int) {
        self.init(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
        })
    }
}
