import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var viewModel: LauncherViewModel
    @State private var confirmClearAll = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Графика и производительность") {
                    Picker("Пресет графики", selection: $viewModel.settings.graphicsPreset) {
                        ForEach(GraphicsPreset.allCases) { preset in
                            Text(preset.rawValue).tag(preset)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Масштаб рендера")
                            Spacer()
                            Text("\(Int(viewModel.settings.resolutionScale * 100))%")
                                .font(.system(.body, design: .monospaced))
                                .foregroundStyle(BeamTheme.accent)
                        }
                        Slider(value: $viewModel.settings.resolutionScale, in: 0.5...1.0, step: 0.05)
                            .tint(BeamTheme.accent)
                    }

                    Picker("Лимит FPS", selection: $viewModel.settings.targetFPS) {
                        Text("30 FPS").tag(30)
                        Text("60 FPS").tag(60)
                        Text("120 FPS (ProMotion)").tag(120)
                    }
                }
                .listRowBackground(BeamTheme.surface)

                Section("Запуск") {
                    Toggle("Проверять структуру перед запуском", isOn: $viewModel.settings.validateBeforeLaunch)
                    Toggle("Показывать консоль при старте", isOn: $viewModel.settings.showConsoleOnLaunch)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Аргументы запуска")
                            .font(.caption)
                            .foregroundStyle(BeamTheme.textSecondary)
                        TextField("-nocrashreport -gfx vulkan", text: $viewModel.settings.customLaunchArguments)
                            .font(.system(.footnote, design: .monospaced))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                }
                .listRowBackground(BeamTheme.surface)

                Section("Хранилище") {
                    LabeledContent("Распаковано архивов", value: "\(viewModel.packages.count)")
                    LabeledContent("Занято места", value: viewModel.formattedTotalStorage)

                    Button(role: .destructive) {
                        confirmClearAll = true
                    } label: {
                        Label("Удалить все распакованные архивы", systemImage: "trash")
                    }
                    .disabled(viewModel.packages.isEmpty)
                }
                .listRowBackground(BeamTheme.surface)

                Section("О приложении") {
                    LabeledContent("Оболочка", value: "BeamLauncher iOS")
                    LabeledContent("Точка подключения движка", value: "EngineBridge.swift")
                }
                .listRowBackground(BeamTheme.surface)
            }
            .scrollContentBackground(.hidden)
            .background(BeamTheme.background)
            .navigationTitle("Настройки")
            .confirmationDialog(
                "Удалить все распакованные архивы?",
                isPresented: $confirmClearAll,
                titleVisibility: .visible
            ) {
                Button("Удалить всё", role: .destructive) {
                    viewModel.deleteAllPackages()
                }
                Button("Отмена", role: .cancel) {}
            }
        }
    }
}
