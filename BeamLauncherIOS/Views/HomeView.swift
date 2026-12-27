import SwiftUI

struct HomeView: View {
    @EnvironmentObject var viewModel: LauncherViewModel
    let onRequestImport: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    heroHeader

                    if viewModel.isExtracting {
                        extractionProgressCard
                    }

                    activePackageCard

                    launchActionButton

                    quickMetricsRow
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(BeamTheme.background.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    HStack(spacing: 8) {
                        Image(systemName: "car.side.rear.open.crop")
                            .foregroundStyle(BeamTheme.accent)
                        Text("BEAMLAUNCHER")
                            .font(.system(size: 16, weight: .black, design: .monospaced))
                            .tracking(1.5)
                            .foregroundStyle(BeamTheme.textPrimary)
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: onRequestImport) {
                        Label("Импорт .zip", systemImage: "plus.circle.fill")
                            .font(.subheadline.weight(.semibold))
                    }
                    .disabled(viewModel.isExtracting)
                }
            }
        }
    }

    private var heroHeader: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(
                colors: [
                    BeamTheme.accent.opacity(0.32),
                    BeamTheme.surfaceElevated,
                    BeamTheme.surface
                ],
                startPoint: .topTrailing,
                endPoint: .bottomLeading
            )

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text("FAN PORT SHELL")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(BeamTheme.accent)
                        .foregroundStyle(.black)
                        .clipShape(Capsule())

                    Text("iOS / ARM64")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(BeamTheme.textSecondary)
                }

                Text("BeamNG.drive")
                    .font(.system(size: 30, weight: .heavy, design: .default))
                    .foregroundStyle(BeamTheme.textPrimary)

                Text("Оболочка лаунчера для распаковки, проверки и запуска ПК-архивов .zip")
                    .font(.footnote)
                    .foregroundStyle(BeamTheme.textSecondary)
            }
            .padding(18)
        }
        .frame(maxWidth: .infinity, minHeight: 145, alignment: .bottomLeading)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(BeamTheme.accent.opacity(0.35), lineWidth: 1)
        )
    }

    private var extractionProgressCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                ProgressView()
                    .tint(BeamTheme.accent)
                Text("Распаковка архива...")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BeamTheme.textPrimary)
                Spacer()
                Text("\(Int(viewModel.extractionProgress * 100))%")
                    .font(.system(.subheadline, design: .monospaced).bold())
                    .foregroundStyle(BeamTheme.accent)
            }

            ProgressView(value: viewModel.extractionProgress)
                .tint(BeamTheme.accent)

            Text(viewModel.extractionStatusText)
                .font(.caption.monospaced())
                .foregroundStyle(BeamTheme.textSecondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .beamCard(highlighted: true)
    }

    private var activePackageCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("АКТИВНЫЙ АРХИВ")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(BeamTheme.textSecondary)
                Spacer()
                if let pkg = viewModel.selectedPackage {
                    statusBadge(for: pkg.report.level)
                }
            }

            if let pkg = viewModel.selectedPackage {
                Text(pkg.name)
                    .font(.title3.bold())
                    .foregroundStyle(BeamTheme.textPrimary)

                Text(pkg.report.summary)
                    .font(.footnote)
                    .foregroundStyle(BeamTheme.textSecondary)

                Divider().overlay(BeamTheme.border)

                HStack(spacing: 14) {
                    miniStat(icon: "internaldrive", value: pkg.formattedSize, label: "Размер")
                    miniStat(icon: "car.fill", value: "\(pkg.report.stats.vehicleZips)", label: "Машины")
                    miniStat(icon: "map.fill", value: "\(pkg.report.stats.levelZips)", label: "Карты")
                    miniStat(icon: "cube.transparent", value: "\(pkg.report.stats.jbeamFiles)", label: "JBeam")
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Архив не выбран")
                        .font(.headline)
                        .foregroundStyle(BeamTheme.textPrimary)
                    Text("Нажми «Выбрать .zip», чтобы импортировать архив ПК-версии BeamNG.drive или пак машин/карт из приложения «Файлы».")
                        .font(.footnote)
                        .foregroundStyle(BeamTheme.textSecondary)
                    Button(action: onRequestImport) {
                        HStack {
                            Image(systemName: "doc.zipper")
                            Text("Выбрать .zip из «Файлов»")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(BeamTheme.surfaceElevated)
                        .foregroundStyle(BeamTheme.accent)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .disabled(viewModel.isExtracting)
                }
            }
        }
        .beamCard()
    }

    private var launchActionButton: some View {
        Button {
            viewModel.launchSelectedPackage()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "play.fill")
                    .font(.title3)
                Text("ЗАПУСТИТЬ")
                    .font(.system(size: 18, weight: .black, design: .monospaced))
                    .tracking(1.5)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(
                viewModel.selectedPackage != nil && !viewModel.isExtracting
                    ? BeamTheme.accent
                    : BeamTheme.surfaceElevated
            )
            .foregroundStyle(
                viewModel.selectedPackage != nil && !viewModel.isExtracting
                    ? Color.black
                    : BeamTheme.textSecondary
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .disabled(viewModel.selectedPackage == nil || viewModel.isExtracting)
    }

    private var quickMetricsRow: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("ГРАФИКА")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(BeamTheme.textSecondary)
                Text("\(viewModel.settings.graphicsPreset.rawValue) • \(viewModel.settings.targetFPS) FPS")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BeamTheme.textPrimary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .beamCard()

            VStack(alignment: .leading, spacing: 4) {
                Text("ХРАНИЛИЩЕ")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(BeamTheme.textSecondary)
                Text("\(viewModel.packages.count) арх. • \(viewModel.formattedTotalStorage)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BeamTheme.textPrimary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .beamCard()
        }
    }

    private func statusBadge(for level: ValidationLevel) -> some View {
        let color = BeamTheme.color(for: level)
        return Text(level.title)
            .font(.system(size: 11, weight: .semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.18))
            .foregroundStyle(color)
            .clipShape(Capsule())
    }

    private func miniStat(icon: String, value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.caption2)
                    .foregroundStyle(BeamTheme.accent)
                Text(value)
                    .font(.system(.subheadline, design: .monospaced).bold())
                    .foregroundStyle(BeamTheme.textPrimary)
            }
            Text(label)
                .font(.caption2)
                .foregroundStyle(BeamTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
