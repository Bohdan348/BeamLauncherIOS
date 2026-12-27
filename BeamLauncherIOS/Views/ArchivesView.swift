import SwiftUI

struct ArchivesView: View {
    @EnvironmentObject var viewModel: LauncherViewModel
    let onRequestImport: () -> Void
    @State private var inspectedPackage: ArchivePackage?

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.packages.isEmpty {
                    emptyState
                } else {
                    List {
                        ForEach(viewModel.packages) { pkg in
                            packageRow(pkg)
                                .listRowBackground(BeamTheme.surface)
                                .listRowSeparatorTint(BeamTheme.border)
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button(role: .destructive) {
                                        viewModel.deletePackage(pkg)
                                    } label: {
                                        Label("Удалить", systemImage: "trash")
                                    }
                                }
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .background(BeamTheme.background)
                }
            }
            .navigationTitle("Архивы (.zip)")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: onRequestImport) {
                        Label("Добавить", systemImage: "plus")
                    }
                    .disabled(viewModel.isExtracting)
                }
            }
            .sheet(item: $inspectedPackage) { pkg in
                ArchiveDetailSheet(package: pkg)
                    .environmentObject(viewModel)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "doc.zipper")
                .font(.system(size: 46))
                .foregroundStyle(BeamTheme.accent)

            Text("Нет распакованных архивов")
                .font(.headline)
                .foregroundStyle(BeamTheme.textPrimary)

            Text("Добавь .zip архив с ПК-файлами BeamNG.drive, машиной или картой. Лаунчер распакует его и проверит структуру.")
                .font(.footnote)
                .foregroundStyle(BeamTheme.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            Button(action: onRequestImport) {
                Text("Импортировать .zip")
                    .fontWeight(.bold)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .background(BeamTheme.accent)
                    .foregroundStyle(.black)
                    .clipShape(Capsule())
            }
            .disabled(viewModel.isExtracting)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(BeamTheme.background.ignoresSafeArea())
    }

    private func packageRow(_ pkg: ArchivePackage) -> some View {
        let isSelected = viewModel.selectedPackage?.id == pkg.id
        let badgeColor = BeamTheme.color(for: pkg.report.level)

        return HStack(spacing: 12) {
            Button {
                viewModel.selectPackage(pkg.id)
            } label: {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? BeamTheme.accent : BeamTheme.textSecondary)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(pkg.name)
                        .font(.headline)
                        .foregroundStyle(BeamTheme.textPrimary)
                        .lineLimit(1)
                    if isSelected {
                        Text("АКТИВЕН")
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(BeamTheme.accentSoft)
                            .foregroundStyle(BeamTheme.accent)
                            .clipShape(Capsule())
                    }
                }

                Text("\(pkg.report.level.title) • \(pkg.formattedSize) • \(pkg.report.stats.totalFiles) файлов")
                    .font(.caption)
                    .foregroundStyle(badgeColor)

                Text(pkg.originalFileName)
                    .font(.caption2.monospaced())
                    .foregroundStyle(BeamTheme.textSecondary)
                    .lineLimit(1)
            }

            Spacer()

            Button {
                inspectedPackage = pkg
            } label: {
                Image(systemName: "info.circle")
                    .foregroundStyle(BeamTheme.textSecondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture {
            viewModel.selectPackage(pkg.id)
        }
    }
}

struct ArchiveDetailSheet: View {
    @EnvironmentObject var viewModel: LauncherViewModel
    @Environment(\.dismiss) private var dismiss
    let package: ArchivePackage

    var body: some View {
        NavigationStack {
            List {
                Section("Сводка") {
                    LabeledContent("Имя", value: package.name)
                    LabeledContent("Исходный файл", value: package.originalFileName)
                    LabeledContent("Размер", value: package.formattedSize)
                    LabeledContent("Файлов / папок", value: "\(package.report.stats.totalFiles) / \(package.report.stats.totalDirectories)")
                    if let ver = package.report.stats.detectedVersion {
                        LabeledContent("Версия", value: ver)
                    }
                }
                .listRowBackground(BeamTheme.surface)

                Section("Проверка структуры BeamNG") {
                    ForEach(package.report.checks) { check in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: check.passed ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                .foregroundStyle(check.passed ? BeamTheme.success : BeamTheme.warning)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(check.title)
                                    .font(.subheadline.weight(.semibold))
                                Text(check.detail)
                                    .font(.caption)
                                    .foregroundStyle(BeamTheme.textSecondary)
                            }
                        }
                    }
                }
                .listRowBackground(BeamTheme.surface)

                Section("Корневые файлы и папки") {
                    let entries = viewModel.listTopLevelEntries(for: package)
                    if entries.isEmpty {
                        Text("Пусто")
                            .foregroundStyle(BeamTheme.textSecondary)
                    } else {
                        ForEach(entries, id: \.self) { entry in
                            Text(entry)
                                .font(.caption.monospaced())
                        }
                    }
                }
                .listRowBackground(BeamTheme.surface)

                Section {
                    Button {
                        viewModel.rescanPackage(package)
                        dismiss()
                    } label: {
                        Label("Перепроверить структуру", systemImage: "arrow.clockwise")
                    }
                }
                .listRowBackground(BeamTheme.surface)
            }
            .scrollContentBackground(.hidden)
            .background(BeamTheme.background)
            .navigationTitle("Инспектор архива")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }
}
