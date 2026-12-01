#if os(iOS)
import HealthKit
import SwiftUI

/// Keep Health readings in memory. The journal database and its exports never
/// receive HealthKit samples, metadata, or identifiers.
@MainActor
enum SexualActivityHealth {
    struct Reading: Identifiable {
        let id: UUID
        let date: Date
        let protectionUsed: Bool?
    }

    enum Protection: String, CaseIterable {
        case used = "Protection used"
        case notUsed = "Protection not used"
        case unspecified = "Leave protection unspecified"

        var value: Bool? {
            switch self {
            case .used: true
            case .notUsed: false
            case .unspecified: nil
            }
        }
    }

    enum Failure: LocalizedError {
        case unavailable, writingDenied

        var errorDescription: String? {
            switch self {
            case .unavailable: "Apple Health is unavailable on this device."
            case .writingDenied: "Allow Felt to write Sexual Activity in Apple Health before saving."
            }
        }
    }

    private static let store = HKHealthStore()
    private static let category = HKCategoryType(.sexualActivity)
    static var isAvailable: Bool {
        #if FELT_WITHOUT_HEALTHKIT
        false
        #else
        HKHealthStore.isHealthDataAvailable()
        #endif
    }

    static var unavailableMessage: String {
        #if FELT_WITHOUT_HEALTHKIT
        "This build needs a HealthKit-enabled signing profile to connect to Apple Health."
        #else
        "Apple Health is unavailable on this device."
        #endif
    }

    static func recentReadings() async throws -> [Reading] {
        guard isAvailable else { throw Failure.unavailable }
        try await store.requestAuthorization(toShare: [], read: [category])
        let end = Date.now
        guard let start = Calendar.current.date(byAdding: .day, value: -30, to: end) else { return [] }
        let values = try await samples(from: start, to: end, limit: 300)
        var seen = Set<UUID>()
        return values.filter { seen.insert($0.uuid).inserted }.map {
            Reading(id: $0.uuid, date: $0.startDate, protectionUsed: $0.metadata?[HKMetadataKeySexualActivityProtectionUsed] as? Bool)
        }
    }

    /// Only the timestamp and explicit protection choice leave Felt. HealthKit's
    /// sync keys prevent a retry or concurrent write for the same journal ID.
    static func send(entryID: UUID, date: Date, protection: Protection) async throws -> Bool {
        guard isAvailable else { throw Failure.unavailable }
        try await store.requestAuthorization(toShare: [category], read: [])
        guard store.authorizationStatus(for: category) == .sharingAuthorized else { throw Failure.writingDenied }
        let syncID = "org.felt.sexual-activity." + entryID.uuidString.lowercased()
        let match = HKQuery.predicateForObjects(withMetadataKey: HKMetadataKeySyncIdentifier, allowedValues: [syncID])
        if let previous = try? await samples(matching: match, limit: 1), !previous.isEmpty { return false }
        if let visible = try? await samples(from: date.addingTimeInterval(-1), to: date.addingTimeInterval(1), limit: 30),
           visible.contains(where: { abs($0.startDate.timeIntervalSince(date)) < 1 }) { return false }
        try Task.checkCancellation()

        var metadata: [String: Any] = [
            HKMetadataKeySyncIdentifier: syncID,
            HKMetadataKeySyncVersion: 1,
            HKMetadataKeyWasUserEntered: true
        ]
        if let used = protection.value { metadata[HKMetadataKeySexualActivityProtectionUsed] = used }
        let sample = HKCategorySample(type: category, value: HKCategoryValue.notApplicable.rawValue,
                                      start: date, end: date, metadata: metadata)
        try await store.save(sample)
        return true
    }

    private static func samples(from start: Date, to end: Date, limit: Int) async throws -> [HKCategorySample] {
        try await samples(matching: HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate), limit: limit)
    }

    private static func samples(matching predicate: NSPredicate, limit: Int) async throws -> [HKCategorySample] {
        let query = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: category, predicate: predicate)],
            sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)], limit: limit
        )
        return try await query.result(for: store)
    }
}

struct SexualActivityHealthView: View {
    @Environment(PrivateJournalAccess.self) private var privateAccess
    @State private var readings: [SexualActivityHealth.Reading] = []
    @State private var request: Task<Void, Never>?
    @State private var finished = false
    @State private var error: String?

    var body: some View {
        Group {
            if privateAccess.isUnlocked {
                List {
                    Section {
                        Button("Read from Apple Health", systemImage: "heart.text.square", action: read)
                            .disabled(request != nil || !SexualActivityHealth.isAvailable)
                        if request != nil { ProgressView("Reading Apple Health") }
                        if !SexualActivityHealth.isAvailable { Text(SexualActivityHealth.unavailableMessage) }
                    } footer: {
                        Text("Felt can display up to 300 Sexual Activity records from the last 30 days. These readings stay in Apple Health. A saved Sex entry in Felt can be sent to Apple Health from its entry actions.")
                    }
                    if finished {
                        Section("Recent records") {
                            if readings.isEmpty { Text("No Sexual Activity records available.") }
                            ForEach(readings) { reading in
                                LabeledContent {
                                    if let used = reading.protectionUsed { Text(used ? "Protection used" : "Protection not used") }
                                } label: { Text(reading.date.formatted(date: .abbreviated, time: .shortened)) }
                            }
                        }
                    }
                }
            } else {
                PrivateRecordsLocked()
            }
        }
        .navigationTitle("Apple Health")
        .modifier(PrivateScreenCover())
        .onChange(of: privateAccess.isUnlocked) { _, unlocked in
            if !unlocked { clear() }
        }
        .onDisappear(perform: clear)
        .alert("Couldn’t read Apple Health", isPresented: Binding(
            get: { error != nil }, set: { if !$0 { error = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: { Text(error ?? "") }
    }

    private func read() {
        request = Task {
            defer { request = nil }
            do {
                let values = try await SexualActivityHealth.recentReadings()
                if !Task.isCancelled && privateAccess.isUnlocked {
                    readings = values
                    finished = true
                }
            } catch {
                if !Task.isCancelled && privateAccess.isUnlocked { self.error = error.localizedDescription }
            }
        }
    }

    private func clear() {
        request?.cancel()
        readings = []
        finished = false
        error = nil
    }
}
#endif
