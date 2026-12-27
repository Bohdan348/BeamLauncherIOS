import Foundation

enum ValidationLevel: String, Codable, CaseIterable {
    case fullPC = "full_pc"
    case modOrAssetPack = "mod_pack"
    case partial = "partial"
    case unknown = "unknown"

    var title: String {
        switch self {
        case .fullPC: return "ПК-сборка BeamNG.drive"
        case .modOrAssetPack: return "Пак ассетов / мод BeamNG"
        case .partial: return "Частичная структура"
        case .unknown: return "Неизвестный архив"
        }
    }

    var badgeColorName: String {
        switch self {
        case .fullPC: return "green"
        case .modOrAssetPack: return "orange"
        case .partial: return "yellow"
        case .unknown: return "red"
        }
    }
}

struct ValidationCheckItem: Identifiable, Codable, Hashable {
    var id: String { title }
    let title: String
    let detail: String
    let passed: Bool
}

struct ArchiveStats: Codable, Hashable {
    var totalFiles: Int = 0
    var totalDirectories: Int = 0
    var vehicleZips: Int = 0
    var levelZips: Int = 0
    var jbeamFiles: Int = 0
    var daeFiles: Int = 0
    var luaFiles: Int = 0
    var hasWindowsExe: Bool = false
    var detectedVersion: String? = nil
    var sampleVehicles: [String] = []
    var sampleLevels: [String] = []
}

struct ArchiveValidationReport: Codable, Hashable {
    let level: ValidationLevel
    let summary: String
    let checks: [ValidationCheckItem]
    let stats: ArchiveStats
}

struct ArchivePackage: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    let originalFileName: String
    let folderName: String
    let importedAt: Date
    let extractedSizeBytes: Int64
    var report: ArchiveValidationReport

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: extractedSizeBytes, countStyle: .file)
    }
}

enum LogLevel: String, Codable, CaseIterable {
    case info = "INFO"
    case success = "OK"
    case warning = "WARN"
    case error = "ERR"
}

struct LogEntry: Identifiable, Hashable {
    let id = UUID()
    let timestamp: Date
    let level: LogLevel
    let message: String

    var formattedTime: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: timestamp)
    }
}

enum GraphicsPreset: String, Codable, CaseIterable, Identifiable {
    case lowest = "Минимум"
    case low = "Низкие"
    case medium = "Средние"
    case high = "Высокие"

    var id: String { rawValue }
}

struct LauncherSettings: Codable, Equatable {
    var graphicsPreset: GraphicsPreset = .low
    var resolutionScale: Double = 0.75
    var targetFPS: Int = 30
    var showConsoleOnLaunch: Bool = true
    var validateBeforeLaunch: Bool = true
    var customLaunchArguments: String = "-nocrashreport -gfx vulkan"
}
