import CloudKit
import SwiftData
import SwiftUI

@main
struct FeltApp: App {
    private let storage: Result<ModelContainer, Error>
    @State private var cloud = FeltCloudSync()
    @AppStorage("felt.appearance") private var appearance: FeltAppearance = .system

    init() {
        storage = Result {
            #if DEBUG
            let process = ProcessInfo.processInfo
            let inMemory = process.arguments.contains("--uitesting-memory")
                || process.environment["XCTestConfigurationFilePath"] != nil
            #else
            let inMemory = false
            #endif
            return try FeltStore.makeContainer(inMemory: inMemory)
        }
    }

    var body: some Scene {
        WindowGroup("Felt") {
            Group {
                switch storage {
                case .success(let container):
                    PreparedFelt().modelContainer(container).environment(cloud)
                case .failure(let error):
                    ContentUnavailableView(
                        "Felt couldn’t open its journal",
                        systemImage: "externaldrive.badge.exclamationmark",
                        description: Text(error.localizedDescription)
                    )
                }
            }
            .preferredColorScheme(appearance.colorScheme)
            .tint(FeltTheme.identity)
        }
        #if os(macOS)
        .defaultSize(width: 1060, height: 780)
        .commands { FeltCommands() }
        #endif
    }
}

private struct PreparedFelt: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var phase
    @Environment(FeltCloudSync.self) private var cloud
    @State private var isReady = false
    @State private var startupError: String?

    var body: some View {
        Group {
            if isReady {
                FeltRoot()
                    .task(id: phase) {
                        guard phase == .active else { return }
                        // Refresh as soon as Felt opens and periodically while
                        // it is visible. Local writes schedule their own sync.
                        while !Task.isCancelled {
                            cloud.request(in: context)
                            do { try await Task.sleep(for: .seconds(60)) }
                            catch { return }
                        }
                    }
                    .onReceive(NotificationCenter.default.publisher(for: .feltStoreCommitted, object: context)) { commit in
                        cloud.didCommit(in: context, changedEntryNames: commit.feltChangedEntryNames)
                    }
                    .onReceive(NotificationCenter.default.publisher(for: .CKAccountChanged)) { _ in
                        cloud.accountChanged(in: context)
                    }
            } else if let startupError {
                ContentUnavailableView {
                    Label("Felt couldn’t load its tracking library", systemImage: "exclamationmark.circle")
                } description: {
                    Text(startupError)
                } actions: {
                    Button("Try Again", action: prepare)
                }
            } else {
                ProgressView("Opening Felt")
            }
        }
        .task { prepare() }
    }

    private func prepare() {
        // The seed is safe to reapply after an interrupted first launch.
        context.autosaveEnabled = false
        do {
            try FeltStore.seedDefinitions(in: context)
            isReady = true
            startupError = nil
        } catch {
            startupError = error.localizedDescription
        }
    }
}

enum FeltAppearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: Self { self }
    var name: String { rawValue.capitalized }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
