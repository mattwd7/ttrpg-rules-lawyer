import Foundation

public enum ThermalLevel: Equatable, Sendable {
    case nominal, fair, serious, critical
}

/// Battery and heat, as last reported by the system.
public struct DeviceConditions: Equatable, Sendable {
    public static let lowBatteryThreshold = 0.2

    /// 0 to 1, or `nil` when unknown (as in the simulator).
    public var batteryLevel: Double?
    public var isCharging: Bool
    public var thermal: ThermalLevel

    public init(batteryLevel: Double? = nil, isCharging: Bool = false, thermal: ThermalLevel = .nominal) {
        self.batteryLevel = batteryLevel
        self.isCharging = isCharging
        self.thermal = thermal
    }

    /// Listening must stop while the iPad is critically hot.
    public var requiresPause: Bool { thermal == .critical }

    public var banners: [DeviceBanner] {
        var banners: [DeviceBanner] = []
        if thermal == .critical {
            banners.append(.tooHot)
        } else if thermal == .serious {
            banners.append(.hot)
        }
        if let batteryLevel, batteryLevel < Self.lowBatteryThreshold, !isCharging {
            banners.append(.lowBattery)
        }
        return banners
    }
}

public enum DeviceBanner: String, Equatable, Identifiable, Sendable {
    case lowBattery, hot, tooHot

    public var id: String { rawValue }

    public var text: String {
        switch self {
        case .lowBattery: "Battery is below 20%. Plug in the iPad to keep listening."
        case .hot: "The iPad is getting hot. Listening pauses if it gets hotter."
        case .tooHot: "Listening paused: the iPad is too hot. Let it cool, then tap Resume."
        }
    }

    public var isSevere: Bool { self == .tooHot }
}
