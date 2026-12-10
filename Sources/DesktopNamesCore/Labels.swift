import Foundation

public struct Label: Codable, Equatable {
    public var name: String
    public var color: Int

    public init(name: String, color: Int) {
        self.name = name
        self.color = color
    }
}

public let labelPaletteCount = 6

public func nextColor(used: [Int], paletteCount: Int) -> Int {
    precondition(paletteCount > 0)
    let occupied = Set(used)
    return (0..<paletteCount).first { !occupied.contains($0) } ?? used.count % paletteCount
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

    public func setName(_ name: String, for key: SpaceKey) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            labels[key.raw] = nil
        } else {
            let color = labels[key.raw]?.color ?? nextColor(used: labels.values.map(\.color), paletteCount: labelPaletteCount)
            labels[key.raw] = Label(name: trimmed, color: color)
        }
        if let data = try? JSONEncoder().encode(labels) {
            defaults.set(data, forKey: "labels")
        }
    }
}
