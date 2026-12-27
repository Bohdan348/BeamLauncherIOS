import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject var viewModel: LauncherViewModel
    @State private var selectedTab: Int = 0
    @State private var isShowingImporter = false

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeView(onRequestImport: { isShowingImporter = true })
                .tabItem {
                    Label("Запуск", systemImage: "play.fill")
                }
                .tag(0)

            ArchivesView(onRequestImport: { isShowingImporter = true })
                .tabItem {
                    Label("Архивы", systemImage: "archivebox.fill")
                }
                .tag(1)

            SettingsView()
                .tabItem {
                    Label("Настройки", systemImage: "slider.horizontal.3")
                }
                .tag(2)

            ConsoleView()
                .tabItem {
                    Label("Консоль", systemImage: "terminal.fill")
                }
                .tag(3)
        }
        .tint(BeamTheme.accent)
        .fileImporter(
            isPresented: $isShowingImporter,
            allowedContentTypes: [.zip],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    viewModel.importZipArchive(from: url)
                }
            case .failure(let error):
                viewModel.alertMessage = "Не удалось выбрать файл: \(error.localizedDescription)"
                viewModel.appendLog(.error, "Ошибка выбора .zip: \(error.localizedDescription)")
            }
        }
        .fullScreenCover(isPresented: $viewModel.isShowingLaunchSession) {
            LaunchSessionView()
                .environmentObject(viewModel)
        }
        .alert("BeamLauncher", isPresented: Binding(
            get: { viewModel.alertMessage != nil },
            set: { if !$0 { viewModel.alertMessage = nil } }
        )) {
            Button("ОК", role: .cancel) {}
        } message: {
            Text(viewModel.alertMessage ?? "")
        }
    }
}
