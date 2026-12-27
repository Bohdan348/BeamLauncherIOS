import SwiftUI

struct ConsoleView: View {
    @EnvironmentObject var viewModel: LauncherViewModel
    @State private var selectedFilter: LogLevel? = nil

    private var filteredLogs: [LogEntry] {
        guard let filter = selectedFilter else { return viewModel.logs }
        return viewModel.logs.filter { $0.level == filter }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                filterBar

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 6) {
                            ForEach(filteredLogs) { entry in
                                HStack(alignment: .top, spacing: 8) {
                                    Text(entry.formattedTime)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(BeamTheme.textSecondary)

                                    Text("[\(entry.level.rawValue)]")
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundStyle(BeamTheme.color(for: entry.level))
                                        .frame(width: 44, alignment: .leading)

                                    Text(entry.message)
                                        .font(.system(size: 12, design: .monospaced))
                                        .foregroundStyle(BeamTheme.textPrimary)
                                        .textSelection(.enabled)
                                }
                                .id(entry.id)
                            }
                        }
                        .padding(12)
                    }
                    .background(Color.black.opacity(0.65))
                    .onChange(of: viewModel.logs.count) { _ in
                        if let lastID = filteredLogs.last?.id {
                            withAnimation {
                                proxy.scrollTo(lastID, anchor: .bottom)
                            }
                        }
                    }
                }
            }
            .background(BeamTheme.background)
            .navigationTitle("Консоль")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        viewModel.clearLogs()
                    } label: {
                        Image(systemName: "trash")
                    }
                }
            }
        }
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(title: "Все", level: nil)
                ForEach(LogLevel.allCases, id: \.self) { level in
                    filterChip(title: level.rawValue, level: level)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .background(BeamTheme.surface)
    }

    private func filterChip(title: String, level: LogLevel?) -> some View {
        let isActive = selectedFilter == level
        return Button {
            selectedFilter = level
        } label: {
            Text(title)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(isActive ? BeamTheme.accent : BeamTheme.surfaceElevated)
                .foregroundStyle(isActive ? Color.black : BeamTheme.textPrimary)
                .clipShape(Capsule())
        }
    }
}
