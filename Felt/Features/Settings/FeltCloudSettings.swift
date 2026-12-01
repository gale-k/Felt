import SwiftData
import SwiftUI

struct FeltCloudSettings: View {
    @Environment(\.modelContext) private var context
    @Environment(FeltCloudSync.self) private var cloud

    var body: some View {
        Form {
            Section {
                Toggle("Sync with iCloud", isOn: Binding(
                    get: { cloud.enabled },
                    set: { cloud.setEnabled($0, in: context) }
                ))
                .disabled(!FeltCloudSync.supported)
                .accessibilityIdentifier("cloudSync.enabled")
                if FeltCloudSync.supported && cloud.enabled {
                    LabeledContent("Status", value: cloud.status)
                    if let date = cloud.lastSync {
                        LabeledContent("Last synced", value: date.formatted(date: .abbreviated, time: .shortened))
                    }
                    Button("Sync Now") { cloud.request(in: context) }
                        .disabled(cloud.working)
                } else if !FeltCloudSync.supported {
                    Text("iCloud sync is unavailable in this build.")
                        .foregroundStyle(.secondary)
                }
            } footer: {
                Text("Keep Felt in sync on devices using the same Apple Account. Saved private entries and attachments sync to your private iCloud database.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("iCloud Sync")
    }
}
