import SwiftUI

enum MemoryPressureLevel: Int, CaseIterable, Equatable {
    case normal = 1
    case warning = 2
    case critical = 4

    var title: String {
        switch self {
        case .normal: "正常"
        case .warning: "偏高"
        case .critical: "严重"
        }
    }

    var subtitle: String {
        switch self {
        case .normal:
            "系统有充足的可用内存，无需处理。"
        case .warning:
            "系统正在压缩或交换内存，建议留意大型应用。"
        case .critical:
            "可用内存严重不足，请尽快关闭占用较高的应用。"
        }
    }

    var color: Color {
        switch self {
        case .normal: Color(red: 0.20, green: 0.78, blue: 0.52)
        case .warning: Color(red: 0.96, green: 0.65, blue: 0.18)
        case .critical: Color(red: 0.95, green: 0.27, blue: 0.31)
        }
    }

    var menuBarSymbol: String {
        switch self {
        case .normal: "memorychip"
        case .warning: "memorychip"
        case .critical: "exclamationmark.triangle.fill"
        }
    }

    static func fromKernelValue(_ value: Int32) -> MemoryPressureLevel {
        if value & Int32(MemoryPressureLevel.critical.rawValue) != 0 {
            return .critical
        }
        if value & Int32(MemoryPressureLevel.warning.rawValue) != 0 {
            return .warning
        }
        return .normal
    }
}
