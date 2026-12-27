import SwiftUI

struct LaunchSessionView: View {
    @EnvironmentObject var viewModel: LauncherViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if viewModel.isLaunching {
                        VStack(spacing: 14) {
                            ProgressView()
                                .scaleEffect(1.3)
                                .tint(BeamTheme.accent)
                            Text("Подготовка среды запуска...")
                                .font(.headline)
                                .foregroundStyle(BeamTheme.textPrimary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 40)
                        .beamCard()
                    } else if let result = viewModel.lastLaunchResult {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 8) {
                                Image(systemName: result.success ? "checkmark.seal.fill" : "xmark.octagon.fill")
                                    .foregroundStyle(result.success ? BeamTheme.success : BeamTheme.danger)
                                    .font(.title2)
                                Text(result.headline)
                                    .font(.headline)
                                    .foregroundStyle(BeamTheme.textPrimary)
                            }

                            Text(result.details)
                                .font(.footnote)
                                .foregroundStyle(BeamTheme.textSecondary)

                            if !result.detectedEntryPoints.isEmpty {
                                Divider().overlay(BeamTheme.border)
                                Text("ОБНАРУЖЕННЫЕ КОМПОНЕНТЫ")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundStyle(BeamTheme.textSecondary)

                                ForEach(result.detectedEntryPoints, id: \.self) { point in
                                    HStack(spacing: 8) {
                                        Image(systemName: "chevron.right")
                                            .font(.caption2)
                                            .foregroundStyle(BeamTheme.accent)
                                        Text(point)
                                            .font(.footnote.monospaced())
                                            .foregroundStyle(BeamTheme.textPrimary)
                                    }
                                }
                            }
                        }
                        .beamCard(highlighted: true)
                    }

                    if viewModel.settings.showConsoleOnLaunch {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("ПОСЛЕДНИЕ СОБЫТИЯ КОНСОЛИ")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundStyle(BeamTheme.textSecondary)

                            ForEach(viewModel.logs.suffix(12)) { entry in
                                Text("[\(entry.formattedTime)] [\(entry.level.rawValue)] \(entry.message)")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(BeamTheme.color(for: entry.level))
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .beamCard()
                    }
                }
                .padding(16)
            }
            .background(BeamTheme.background.ignoresSafeArea())
            .navigationTitle("Сессия запуска")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Закрыть") {
                        dismiss()
                    }
                    .foregroundStyle(BeamTheme.accent)
                }
            }
        }
    }
}
