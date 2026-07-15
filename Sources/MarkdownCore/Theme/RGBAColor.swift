//
//  RGBAColor.swift
//  MarkdownCore
//
//  Platform-agnostic sRGB color value (no SwiftUI / AppKit / UIKit).
//

import Foundation

/// An sRGB color stored as 0…1 floating-point components.
public struct RGBAColor: Hashable, Sendable, Codable {
    public var red: Double
    public var green: Double
    public var blue: Double
    public var alpha: Double

    public init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    /// Creates a color from 0…255 integer components.
    public init(r: UInt8, g: UInt8, b: UInt8, a: UInt8 = 255) {
        self.red = Double(r) / 255
        self.green = Double(g) / 255
        self.blue = Double(b) / 255
        self.alpha = Double(a) / 255
    }

    /// Creates a color from a 24- or 32-bit hex integer (e.g. `0xFF5733` or `0xFF5733FF`).
    public init(hex: UInt32, includesAlpha: Bool = false) {
        if includesAlpha {
            self.red = Double((hex >> 24) & 0xFF) / 255
            self.green = Double((hex >> 16) & 0xFF) / 255
            self.blue = Double((hex >> 8) & 0xFF) / 255
            self.alpha = Double(hex & 0xFF) / 255
        } else {
            self.red = Double((hex >> 16) & 0xFF) / 255
            self.green = Double((hex >> 8) & 0xFF) / 255
            self.blue = Double(hex & 0xFF) / 255
            self.alpha = 1
        }
    }

    public func withAlpha(_ alpha: Double) -> RGBAColor {
        var copy = self
        copy.alpha = alpha
        return copy
    }

    // MARK: - Named colors

    public static let clear = RGBAColor(red: 0, green: 0, blue: 0, alpha: 0)
    public static let black = RGBAColor(red: 0, green: 0, blue: 0)
    public static let white = RGBAColor(red: 1, green: 1, blue: 1)
    public static let gray = RGBAColor(red: 0.5, green: 0.5, blue: 0.5)
    public static let red = RGBAColor(red: 1, green: 0, blue: 0)
    public static let green = RGBAColor(red: 0, green: 1, blue: 0)
    public static let blue = RGBAColor(red: 0, green: 0, blue: 1)
    public static let purple = RGBAColor(hex: 0xAF52DE)
    public static let orange = RGBAColor(hex: 0xFF9500)
    public static let yellow = RGBAColor(hex: 0xFFCC00)
    public static let teal = RGBAColor(hex: 0x30B0C7)
}
