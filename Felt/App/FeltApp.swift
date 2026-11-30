import SwiftData
import SwiftUI

@main
struct FeltApp: App {
    private let storage: Result<ModelContainer, Error>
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
                    PreparedFelt().modelContainer(container)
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
    @State private var isReady = false
    @State private var startupError: String?

    var body: some View {
        Group {
            if isReady {
                FeltRoot()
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
