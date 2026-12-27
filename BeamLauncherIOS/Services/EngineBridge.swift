import Foundation

/// Hook interface where a future native renderer (SceneKit / Metal / JBeam parser / WebView)
/// can be plugged into the launcher shell without rewriting the UI.
protocol BeamEngineRuntime {
    var runtimeName: String { get }
    func prepareLaunch(
        package: ArchivePackage,
        packageDirectory: URL,
        settings: LauncherSettings,
        log: @escaping (LogLevel, String) -> Void
    ) async -> EngineLaunchResult
}

struct EngineLaunchResult {
    let success: Bool
    let headline: String
    let details: String
    let detectedEntryPoints: [String]
}

/// Default shell runtime that performs pre-flight checks on the unpacked PC archive
/// and reports readiness for a custom iOS engine backend.
final class ShellRuntimeStub: BeamEngineRuntime {
    let runtimeName = "BeamLauncher Shell Runtime v0.1 (Stub)"

    func prepareLaunch(
        package: ArchivePackage,
        packageDirectory: URL,
        settings: LauncherSettings,
        log: @escaping (LogLevel, String) -> Void
    ) async -> EngineLaunchResult {
        log(.info, "Инициализация \(runtimeName)...")
        try? await Task.sleep(nanoseconds: 250_000_000)

        log(.info, "Монтирование директории пакета: \(package.folderName)")
        log(.info, "Пресет графики: \(settings.graphicsPreset.rawValue), масштаб: \(Int(settings.resolutionScale * 100))%, лимит FPS: \(settings.targetFPS)")

        if !settings.customLaunchArguments.isEmpty {
            log(.info, "Аргументы запуска: \(settings.customLaunchArguments)")
        }

        try? await Task.sleep(nanoseconds: 250_000_000)

        let stats = package.report.stats
        var entryPoints: [String] = []
        if stats.hasWindowsExe {
            log(.warning, "Найден Windows-бинарник (.exe) — на iOS ARM64 прямой запуск невозможен, требуется нативный порт движка.")
            entryPoints.append("PC Binary (требует нативный слой)")
        }
        if stats.vehicleZips > 0 || stats.jbeamFiles > 0 {
            log(.success, "Найдены данные транспорта: \(stats.vehicleZips) zip / \(stats.jbeamFiles) .jbeam / \(stats.daeFiles) .dae")
            entryPoints.append("Vehicles & JBeam (\(stats.vehicleZips) zip, \(stats.jbeamFiles) .jbeam)")
        }
        if stats.levelZips > 0 {
            log(.success, "Найдены карты: \(stats.levelZips) zip")
            entryPoints.append("Levels (\(stats.levelZips) zip)")
        }
        if stats.luaFiles > 0 {
            log(.info, "Найдено Lua-скриптов: \(stats.luaFiles)")
            entryPoints.append("Lua Scripts (\(stats.luaFiles))")
        }

        log(.success, "Предзагрузка оболочки завершена. Точка подключения: EngineBridge.swift")

        return EngineLaunchResult(
            success: true,
            headline: "Оболочка готова к подключению движка",
            details: "Архив «\(package.name)» успешно смонтирован и проверен. Чтобы перейти к рендерингу 3D-сцены или физике, подключите свой рендерер в EngineBridge.swift.",
            detectedEntryPoints: entryPoints
        )
    }
}
