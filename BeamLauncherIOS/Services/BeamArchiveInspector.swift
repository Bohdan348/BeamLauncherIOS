import Foundation

/// Scans an extracted directory to detect PC BeamNG.drive game structure, mods, vehicles, levels, and scripts.
enum BeamArchiveInspector {
    static func inspect(directoryURL: URL) -> ArchiveValidationReport {
        let fm = FileManager.default
        var stats = ArchiveStats()

        var hasContentDir = false
        var hasVehiclesDir = false
        var hasLevelsDir = false
        var hasLuaDir = false
        var hasUIDir = false
        var hasBin64Dir = false

        if let enumerator = fm.enumerator(
            at: directoryURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) {
            for case let fileURL as URL in enumerator {
                let relative = fileURL.path.replacingOccurrences(of: directoryURL.path + "/", with: "")
                let lowerRel = relative.lowercased()
                let isDir = (try? fileURL.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false

                if isDir {
                    stats.totalDirectories += 1
                    let lastComp = fileURL.lastPathComponent.lowercased()
                    if lastComp == "content" { hasContentDir = true }
                    if lastComp == "vehicles" { hasVehiclesDir = true }
                    if lastComp == "levels" { hasLevelsDir = true }
                    if lastComp == "lua" { hasLuaDir = true }
                    if lastComp == "ui" { hasUIDir = true }
                    if lastComp == "bin64" { hasBin64Dir = true }
                    continue
                }

                stats.totalFiles += 1
                let ext = fileURL.pathExtension.lowercased()
                let fileName = fileURL.lastPathComponent.lowercased()

                if fileName == "beamng.drive.exe" || fileName == "beamng.drive.x64.exe" {
                    stats.hasWindowsExe = true
                }

                if fileName == "version.txt" || fileName == "integrity.json" {
                    if let content = try? String(contentsOf: fileURL, encoding: .utf8) {
                        let firstLine = content.components(separatedBy: .newlines).first?.trimmingCharacters(in: .whitespacesAndNewlines)
                        if let firstLine, !firstLine.isEmpty, firstLine.count <= 40 {
                            stats.detectedVersion = firstLine
                        }
                    }
                }

                switch ext {
                case "jbeam":
                    stats.jbeamFiles += 1
                case "dae":
                    stats.daeFiles += 1
                case "lua":
                    stats.luaFiles += 1
                case "zip":
                    if lowerRel.contains("vehicles/") {
                        stats.vehicleZips += 1
                        if stats.sampleVehicles.count < 12 {
                            stats.sampleVehicles.append(fileURL.deletingPathExtension().lastPathComponent)
                        }
                    } else if lowerRel.contains("levels/") {
                        stats.levelZips += 1
                        if stats.sampleLevels.count < 12 {
                            stats.sampleLevels.append(fileURL.deletingPathExtension().lastPathComponent)
                        }
                    }
                default:
                    break
                }
            }
        }

        let checks: [ValidationCheckItem] = [
            ValidationCheckItem(
                title: "Исполняемые файлы ПК (Bin64 / .exe)",
                detail: stats.hasWindowsExe || hasBin64Dir
                    ? "Найдены файлы Windows-сборки (требуется адаптация под iOS runtime)"
                    : "Не найдены (возможно, это мод-пак или архив с ассетами)",
                passed: stats.hasWindowsExe || hasBin64Dir
            ),
            ValidationCheckItem(
                title: "Контент: машины (vehicles / .jbeam)",
                detail: "Архивов машин: \(stats.vehicleZips), файлов .jbeam: \(stats.jbeamFiles), 3D .dae: \(stats.daeFiles)",
                passed: hasVehiclesDir || stats.vehicleZips > 0 || stats.jbeamFiles > 0
            ),
            ValidationCheckItem(
                title: "Контент: карты (levels)",
                detail: "Архивов карт: \(stats.levelZips)",
                passed: hasLevelsDir || stats.levelZips > 0
            ),
            ValidationCheckItem(
                title: "Скрипты и интерфейс (lua / ui)",
                detail: "Файлов .lua: \(stats.luaFiles)\(hasUIDir ? ", папка UI найдена" : "")",
                passed: hasLuaDir || stats.luaFiles > 0 || hasUIDir
            )
        ]

        let level: ValidationLevel
        let summary: String

        if (stats.hasWindowsExe || hasBin64Dir) && (hasContentDir || stats.vehicleZips > 0 || stats.levelZips > 0) {
            level = .fullPC
            summary = "Обнаружена структура ПК-версии BeamNG.drive. Архив готов к подключению к слою запуска."
        } else if stats.jbeamFiles > 0 || stats.vehicleZips > 0 || stats.levelZips > 0 || stats.daeFiles > 0 {
            level = .modOrAssetPack
            summary = "Обнаружен пакет ассетов/модов BeamNG (.jbeam / .dae / vehicles / levels)."
        } else if stats.luaFiles > 0 || hasContentDir || hasUIDir {
            level = .partial
            summary = "Найдены частичные файлы BeamNG (скрипты или UI), но нет машин и карт."
        } else {
            level = .unknown
            summary = "Файлы BeamNG.drive не распознаны. Архив всё равно распакован и доступен в менеджере."
        }

        return ArchiveValidationReport(
            level: level,
            summary: summary,
            checks: checks,
            stats: stats
        )
    }
}
