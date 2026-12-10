import Foundation

public struct RGB: Hashable {
    public let red: UInt8
    public let green: UInt8
    public let blue: UInt8

    public init(red: UInt8, green: UInt8, blue: UInt8) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    public init(hex: Int) {
        self.init(red: UInt8((hex >> 16) & 0xFF), green: UInt8((hex >> 8) & 0xFF), blue: UInt8(hex & 0xFF))
    }

    // Accepts "#4C9BFF", "4c9bff", or three 0-255 components such as "76, 155, 255".
    public init?(parsing text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(whereSeparator: { $0 == "," || $0 == " " })
        if parts.count == 3, let red = UInt8(parts[0]), let green = UInt8(parts[1]), let blue = UInt8(parts[2]) {
            self.init(red: red, green: green, blue: blue)
            return
        }
        let digits = trimmed.hasPrefix("#") ? trimmed.dropFirst() : Substring(trimmed)
        guard digits.count == 6, let value = Int(digits, radix: 16) else { return nil }
        self.init(hex: value)
    }

    public var hex: Int { Int(red) << 16 | Int(green) << 8 | Int(blue) }
    public var hexString: String { String(format: "#%02X%02X%02X", red, green, blue) }
}

public let labelPalette: [RGB] = [0x4C9BFF, 0xFF9F43, 0x2EC4B6, 0xB18CFF, 0xFF6B9A, 0xFFD166].map(RGB.init(hex:))

public struct Label: Codable, Equatable {
    public var name: String
    public var color: RGB

    public init(name: String, color: RGB) {
        self.name = name
        self.color = color
    }

    private enum CodingKeys: String, CodingKey { case name, rgb, color }

    // Labels saved before custom colors stored "color" as an index into labelPalette.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decode(String.self, forKey: .name)
        if let hex = try container.decodeIfPresent(Int.self, forKey: .rgb) {
            color = RGB(hex: hex)
        } else {
            let index = try container.decode(Int.self, forKey: .color)
            color = labelPalette[(index % labelPalette.count + labelPalette.count) % labelPalette.count]
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        try container.encode(color.hex, forKey: .rgb)
    }
}

public func nextColor(used: [RGB]) -> RGB {
    let occupied = Set(used)
    return labelPalette.first { !occupied.contains($0) } ?? labelPalette[used.count % labelPalette.count]
}

public final class LabelStore {
    private let defaults: UserDefaults
    public private(set) var labels: [String: Label]

    public var enabled: Bool {
        get { defaults.bool(forKey: "enabled") }
        set { defaults.set(newValue, forKey: "enabled") }
    }

    public var renameOnClick: Bool {
        get { defaults.bool(forKey: "renameOnClick") }
        set { defaults.set(newValue, forKey: "renameOnClick") }
    }

    public init(defaults: UserDefaults) {
        self.defaults = defaults
        defaults.register(defaults: ["enabled": true])
        labels = defaults.data(forKey: "labels")
            .flatMap { try? JSONDecoder().decode([String: Label].self, from: $0) } ?? [:]
    }

    public func color(for key: SpaceKey) -> RGB {
        labels[key.raw]?.color ?? nextColor(used: labels.values.map(\.color))
    }

    public func setName(_ name: String, for key: SpaceKey) {
        setLabel(name: name, color: color(for: key), for: key)
    }

    public func setLabel(name: String, color: RGB, for key: SpaceKey) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        labels[key.raw] = trimmed.isEmpty ? nil : Label(name: trimmed, color: color)
        if let data = try? JSONEncoder().encode(labels) {
            defaults.set(data, forKey: "labels")
        }
    }
}
