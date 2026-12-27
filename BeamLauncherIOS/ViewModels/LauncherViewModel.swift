import Foundation
import SwiftUI

@MainActor
final class LauncherViewModel: ObservableObject {
    @Published var packages: [ArchivePackage] = []
    @Published var selectedPackageID: UUID?
    @Published var settings: LauncherSettings = LauncherSettings() {
        didSet { saveSettings() }
    }
    @Published var logs: [LogEntry] = []

    // Import & Extraction State
    @Published var isExtracting = false
    @Published var extractionProgress: Double = 0
    @Published var extractionStatusText: String = ""
    @Published var alertMessage: String?

    // Launch Session State
    @Published var isShowingLaunchSession = false
    @Published var isLaunching = false
    @Published var lastLaunchResult: EngineLaunchResult?

    private let runtime: BeamEngineRuntime
    private let fm = FileManager.default
    private let settingsKey = "beamlauncher.settings.v1"
    private let selectedKey = "beamlauncher.selectedPackageID.v1"

    init(runtime: BeamEngineRuntime = ShellRuntimeStub()) {
        self.runtime = runtime
        loadSettings()
        loadPackages()
        appendLog(.info, "BeamLauncher iOS инициализирован. Пакетов: \(packages.count).")
    }

    var selectedPackage: ArchivePackage? {
        guard let id = selectedPackageID else { return packages.first }
        return packages.first(where: { $0.id == id }) ?? packages.first
    }

    var totalStorageBytes: Int64 {
        packages.reduce(0) { $0 + $1.extractedSizeBytes }
    }

    var formattedTotalStorage: String {
        ByteCountFormatter.string(fromByteCount: totalStorageBytes, countStyle: .file)
    }

    // MARK: - Storage Paths

    var rootDirectoryURL: URL {
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("BeamLauncher", isDirectory: true)
    }

    var packagesDirectoryURL: URL {
        rootDirectoryURL.appendingPathComponent("Packages", isDirectory: true)
    }

    private var indexFileURL: URL {
        rootDirectoryURL.appendingPathComponent("packages.json")
    }

    func directoryURL(for package: ArchivePackage) -> URL {
        packagesDirectoryURL.appendingPathComponent(package.folderName, isDirectory: true)
    }

    // MARK: - Logging

    func appendLog(_ level: LogLevel, _ message: String) {
        logs.append(LogEntry(timestamp: Date(), level: level, message: message))
        if logs.count > 500 {
            logs.removeFirst(logs.count - 500)
        }
    }

    func clearLogs() {
        logs.removeAll()
        appendLog(.info, "Консоль очищена.")
    }

    // MARK: - Archive Import & Extraction

    func importZipArchive(from sourceURL: URL) {
        guard !isExtracting else { return }

        isExtracting = true
        extractionProgress = 0
        extractionStatusText = "Подготовка архива..."
        let fileName = sourceURL.lastPathComponent
        appendLog(.info, "Начат импорт архива: \(fileName)")

        let destRoot = packagesDirectoryURL
        let folderName = "pkg_\(Int(Date().timeIntervalSince1970))_\(UUID().uuidString.prefix(6))"
        let destDir = destRoot.appendingPathComponent(folderName, isDirectory: true)

        Task.detached(priority: .userInitiated) {
            let scoped = sourceURL.startAccessingSecurityScopedResource()
            defer {
                if scoped {
                    sourceURL.stopAccessingSecurityScopedResource()
                }
            }

            do {
                try FileManager.default.createDirectory(at: destRoot, withIntermediateDirectories: true)

                let extractedSize = try ZipExtractor.extract(zipURL: sourceURL, to: destDir) { progress in
                    Task { @MainActor in
                        self.extractionProgress = progress.fraction
                        self.extractionStatusText = "Распаковка (\(progress.completedEntries)/\(progress.totalEntries)): \(progress.currentFileName)"
                    }
                }

                await MainActor.run {
                    self.extractionStatusText = "Анализ структуры файлов BeamNG..."
                }

                let report = BeamArchiveInspector.inspect(directoryURL: destDir)
                let cleanName = sourceURL.deletingPathExtension().lastPathComponent

                let pkg = ArchivePackage(
                    id: UUID(),
                    name: cleanName,
                    originalFileName: fileName,
                    folderName: folderName,
                    importedAt: Date(),
                    extractedSizeBytes: extractedSize,
                    report: report
                )

                await MainActor.run {
                    self.packages.insert(pkg, at: 0)
                    self.selectPackage(pkg.id)
                    self.savePackages()
                    self.isExtracting = false
                    self.extractionProgress = 1.0
                    self.extractionStatusText = ""
                    self.appendLog(.success, "Архив «\(cleanName)» распакован (\(pkg.formattedSize)). Статус: \(report.level.title).")
                }
            } catch {
                try? FileManager.default.removeItem(at: destDir)
                await MainActor.run {
                    self.isExtracting = false
                    self.extractionProgress = 0
                    self.extractionStatusText = ""
                    self.alertMessage = error.localizedDescription
                    self.appendLog(.error, "Ошибка распаковки \(fileName): \(error.localizedDescription)")
                }
            }
        }
    }

    func selectPackage(_ id: UUID) {
        selectedPackageID = id
        UserDefaults.standard.set(id.uuidString, forKey: selectedKey)
    }

    func rescanPackage(_ package: ArchivePackage) {
        let dir = directoryURL(for: package)
        appendLog(.info, "Повторная проверка пакета «\(package.name)»...")
        let report = BeamArchiveInspector.inspect(directoryURL: dir)
        if let idx = packages.firstIndex(where: { $0.id == package.id }) {
            packages[idx].report = report
            savePackages()
            appendLog(.success, "Проверка завершена: \(report.level.title)")
        }
    }

    func deletePackage(_ package: ArchivePackage) {
        let dir = directoryURL(for: package)
        try? fm.removeItem(at: dir)
        packages.removeAll(where: { $0.id == package.id })
        if selectedPackageID == package.id {
            selectedPackageID = packages.first?.id
        }
        savePackages()
        appendLog(.warning, "Удалён архив «\(package.name)».")
    }

    func deleteAllPackages() {
        for pkg in packages {
            try? fm.removeItem(at: directoryURL(for: pkg))
        }
        packages.removeAll()
        selectedPackageID = nil
        savePackages()
        appendLog(.warning, "Все распакованные архивы удалены.")
    }

    func listTopLevelEntries(for package: ArchivePackage) -> [String] {
        let dir = directoryURL(for: package)
        guard let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) else {
            return []
        }
        return items.map { url in
            let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            return isDir ? "📁 \(url.lastPathComponent)/" : "📄 \(url.lastPathComponent)"
        }.sorted()
    }

    // MARK: - Launch Sequence

    func launchSelectedPackage() {
        guard let pkg = selectedPackage else {
            alertMessage = "Сначала добавьте .zip архив во вкладке «Архивы»."
            appendLog(.warning, "Попытка запуска без выбранного архива.")
            return
        }

        isShowingLaunchSession = true
        isLaunching = true
        lastLaunchResult = nil
        appendLog(.info, "Запуск пакета «\(pkg.name)»...")

        let dir = directoryURL(for: pkg)
        let currentSettings = settings

        Task {
            let result = await runtime.prepareLaunch(
                package: pkg,
                packageDirectory: dir,
                settings: currentSettings
            ) { level, message in
                Task { @MainActor in
                    self.appendLog(level, message)
                }
            }

            self.lastLaunchResult = result
            self.isLaunching = false
        }
    }

    // MARK: - Persistence

    private func loadPackages() {
        guard let data = try? Data(contentsOf: indexFileURL),
              let decoded = try? JSONDecoder().decode([ArchivePackage].self, from: data) else {
            packages = []
            return
        }
        // Filter out packages whose directory was removed manually via Files app
        packages = decoded.filter { fm.fileExists(atPath: directoryURL(for: $0).path) }
        if let savedID = UserDefaults.standard.string(forKey: selectedKey),
           let uuid = UUID(uuidString: savedID),
           packages.contains(where: { $0.id == uuid }) {
            selectedPackageID = uuid
        } else {
            selectedPackageID = packages.first?.id
        }
    }

    private func savePackages() {
        do {
            try fm.createDirectory(at: rootDirectoryURL, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(packages)
            try data.write(to: indexFileURL, options: .atomic)
        } catch {
            appendLog(.error, "Не удалось сохранить индекс архивов: \(error.localizedDescription)")
        }
    }

    private func loadSettings() {
        guard let data = UserDefaults.standard.data(forKey: settingsKey),
              let decoded = try? JSONDecoder().decode(LauncherSettings.self, from: data) else {
            return
        }
        settings = decoded
    }

    private func saveSettings() {
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: settingsKey)
        }
    }
}
