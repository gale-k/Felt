import LocalAuthentication
import SwiftUI

extension EnvironmentValues {
    @Entry var sensitivePolicy = SensitiveJournalPolicy()
}

/// A private session is local to the window and ends when it backgrounds.
@MainActor
@Observable
final class PrivateJournalAccess {
    private(set) var isUnlocked = false
    private(set) var isAuthenticating = false
    private var generation = UUID()

    func unlock() async throws {
        guard !isUnlocked, !isAuthenticating else { return }
        #if DEBUG && targetEnvironment(simulator)
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("--uitesting-memory") && arguments.contains("--uitesting-unlock-private") {
            isUnlocked = true
            return
        }
        #endif

        let attempt = generation
        let authentication = LAContext()
        isAuthenticating = true
        defer { isAuthenticating = false }
        let allowed = try await authentication.evaluatePolicy(
            .deviceOwnerAuthentication, localizedReason: "View private records in Felt."
        )
        if allowed && attempt == generation { isUnlocked = true }
    }

    func lock() {
        generation = UUID()
        isUnlocked = false
    }
}

struct PrivateAccessButton: View {
    @Environment(PrivateJournalAccess.self) private var access
    @State private var problem: String?

    var body: some View {
        Button {
            if access.isUnlocked {
                access.lock()
            } else {
                Task {
                    do { try await access.unlock() }
                    catch let error as LAError where error.code == .userCancel || error.code == .systemCancel {}
                    catch { problem = error.localizedDescription }
                }
            }
        } label: {
            Label(access.isUnlocked ? "Lock private records" : "Unlock private records",
                  systemImage: access.isUnlocked ? "lock.open" : "lock")
        }
        .disabled(access.isAuthenticating)
        .accessibilityIdentifier("privacy.access")
        .alert("Couldn’t unlock private records", isPresented: Binding(
            get: { problem != nil }, set: { if !$0 { problem = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: { Text(problem ?? "") }
    }
}

struct PrivateRecordsLocked: View {
    var body: some View {
        ContentUnavailableView {
            Label("Private records", systemImage: "lock")
        } description: {
            Text("Authenticate with your device to view this information.")
        } actions: {
            PrivateAccessButton()
        }
    }
}

/// Cover authenticated content before the system takes an app-switcher snapshot.
struct PrivateScreenCover: ViewModifier {
    @Environment(\.scenePhase) private var phase
    func body(content: Content) -> some View {
        content.overlay {
            if phase != .active {
                FeltTheme.canvas.ignoresSafeArea()
                    .overlay { Image(systemName: "lock").foregroundStyle(FeltTheme.identity) }
                    .accessibilityLabel("Felt is private")
            }
        }
    }
}
