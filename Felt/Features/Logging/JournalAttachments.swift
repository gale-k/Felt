import AVFAudio
import Combine
import PhotosUI
import QuickLook
import SwiftUI
import UniformTypeIdentifiers

enum VoiceRecordingBudget {
    private static let encoderBitsPerSecond = 32_000
    static let sampleRate: Double = 24_000

    static var encoderSettings: [String: Any] {
        [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC), AVSampleRateKey: sampleRate, AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: encoderBitsPerSecond, AVEncoderBitRateStrategyKey: AVAudioBitRateStrategy_Constant
        ]
    }

    // Leave room for the AAC packet table, the container header and bitrate
    // variations. At least one second must fit before we ask for the microphone.
    static func duration(remainingBytes: Int) -> TimeInterval? {
        let containerReserve = 64 * 1_024
        let bytesPerSecond = encoderBitsPerSecond / 8 * 3 / 2
        guard remainingBytes >= containerReserve + bytesPerSecond else { return nil }
        return TimeInterval((remainingBytes - containerReserve) / bytesPerSecond)
    }
}

struct JournalAttachments: View {
    @Binding var items: [JournalAttachment]?
    @Binding var recording: Bool
    @Binding var photo: PhotosPickerItem?
    var previewsRequireUnlock = false
    @State private var importing = false
    @State private var authorising = false
    @State private var recorder: AVAudioRecorder?
    @State private var recorderEvents: VoiceRecorderEvents?
    @State private var voiceStatus: String?
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            WrappingSelectionLayout {
                PhotosPicker(selection: $photo, matching: .images) {
                    Label("Photo", systemImage: "photo").frame(minHeight: 44)
                }
                .disabled(recording)
                Button("File", systemImage: "paperclip") { importing = true }
                    .frame(minHeight: 44)
                    .disabled(recording)
                Button(recording ? "Stop recording" : "Voice note", systemImage: recording ? "stop.circle.fill" : "mic") {
                    if recording {
                        stopRecording()
                    } else {
                        Task { await startRecording() }
                    }
                }
                .frame(minHeight: 44)
                // A pending photo must settle before recording reserves the remaining space.
                .disabled(authorising || photo != nil)
            }
            .buttonStyle(.borderless)
            if photo != nil { ProgressView("Adding photo…") }
            if let voiceStatus {
                Text(voiceStatus)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            JournalAttachmentRows(items: items ?? [], previewsRequireUnlock: previewsRequireUnlock) { id in
                items?.removeAll { $0.id == id }
            }
            .disabled(recording)
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.image, .audio, .pdf, .text]) { result in
            do {
                try append(JournalAttachment.file(at: result.get()))
            } catch {
                self.error = error.localizedDescription
            }
        }
        .onDisappear { stopRecording() }
        #if os(iOS)
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)
            .receive(on: RunLoop.main)) { notification in
            guard recorder != nil,
                  let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  AVAudioSession.InterruptionType(rawValue: raw) == .began else { return }
            // Interrupted recordings have no recorder completion callback.
            stopRecording(notice: "Recording was interrupted. Felt added the audio recorded so far.")
        }
        #endif
        .alert("Attachment couldn’t be added", isPresented: Binding(
            get: { error != nil }, set: { if !$0 { error = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(error ?? "")
        }
    }

    private func append(_ item: JournalAttachment) throws {
        items = try item.appended(to: items)
    }

    @MainActor
    private func startRecording() async {
        guard !recording, photo == nil else { return }
        voiceStatus = nil
        guard let duration = VoiceRecordingBudget.duration(remainingBytes: JournalAttachment.remainingBytes(after: items)) else {
            error = "There isn’t enough room for a voice note. Remove an attachment to make space."
            return
        }
        authorising = true
        // Keep the composer open while the permission prompt or recorder owns the input.
        recording = true
        defer { authorising = false }
        let permission = await AVAudioApplication.requestRecordPermission()
        guard recording else { return }
        guard permission else {
            recording = false
            error = "Allow microphone access in System Settings to record a voice note."
            return
        }
        let url = FileManager.default.temporaryDirectory.appending(path: "felt-voice-\(UUID()).m4a")
        do {
            #if os(iOS)
            try AVAudioSession.sharedInstance().setCategory(.record, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            #endif
            let audio = try AVAudioRecorder(url: url, settings: VoiceRecordingBudget.encoderSettings)
            let events = VoiceRecorderEvents { id, finished in
                // The callback can arrive after Stop or after a new recording starts.
                guard let recorder, ObjectIdentifier(recorder) == id else { return }
                stopRecording(notice: finished
                    ? "Voice note added. Felt stopped recording before the entry’s attachment limit."
                    : "Recording was interrupted. Felt added the audio recorded so far.")
            }
            audio.delegate = events
            guard audio.record(forDuration: duration) else { throw CocoaError(.fileWriteUnknown) }
            recorderEvents = events
            recorder = audio
        } catch {
            try? FileManager.default.removeItem(at: url)
            #if os(iOS)
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            #endif
            recording = false
            self.error = "Felt couldn’t start recording."
        }
    }

    private func stopRecording(notice: String? = nil) {
        recording = false
        guard let audio = recorder else { return }
        recorder = nil
        audio.delegate = nil
        recorderEvents = nil
        audio.stop()
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
        defer { try? FileManager.default.removeItem(at: audio.url) }
        do {
            let recorded = try JournalAttachment.file(at: audio.url)
            try append(JournalAttachment(fileName: "Voice note.m4a", type: UTType.mpeg4Audio.identifier, data: recorded.data))
            voiceStatus = notice
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// AVAudioRecorder keeps its delegate weakly. Hand results back to the view on
/// the main actor without keeping the recorder or SwiftUI state on the callback queue.
@MainActor
private final class VoiceRecorderEvents: NSObject, AVAudioRecorderDelegate {
    private let finish: (ObjectIdentifier, Bool) -> Void

    init(finish: @escaping (ObjectIdentifier, Bool) -> Void) {
        self.finish = finish
    }

    nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        report(ObjectIdentifier(recorder), finished: flag)
    }

    nonisolated func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
        report(ObjectIdentifier(recorder), finished: false)
    }

    private nonisolated func report(_ id: ObjectIdentifier, finished: Bool) {
        Task { @MainActor [weak self] in self?.finish(id, finished) }
    }
}

struct JournalAttachmentRows: View {
    @Environment(PrivateJournalAccess.self) private var privateAccess
    let items: [JournalAttachment]
    var previewsRequireUnlock = false
    var onRemove: ((UUID) -> Void)?
    @State private var preview: URL?
    @State private var folder: URL?
    @State private var previewFailed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(items) { item in
                HStack {
                    Button {
                        open(item)
                    } label: {
                        Label(item.fileName, systemImage: item.symbol)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    Spacer()
                    if let onRemove {
                        Button(role: .destructive) { onRemove(item.id) } label: {
                            Image(systemName: "minus.circle").frame(width: 44, height: 44)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Remove \(item.fileName)")
                    }
                }
            }
        }
        .quickLookPreview($preview)
        .onChange(of: preview) { _, url in
            if url == nil { cleanPreview() }
        }
        .onChange(of: privateAccess.isUnlocked) { _, unlocked in
            if previewsRequireUnlock && !unlocked {
                preview = nil
                cleanPreview()
            }
        }
        .onDisappear(perform: cleanPreview)
        .alert("Felt couldn’t preview the attachment", isPresented: $previewFailed) {
            Button("OK", role: .cancel) {}
        }
    }

    private func open(_ item: JournalAttachment) {
        guard !previewsRequireUnlock || privateAccess.isUnlocked else { return }
        cleanPreview()
        do {
            let directory = FileManager.default.temporaryDirectory.appending(path: "felt-preview-\(UUID())", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
            folder = directory
            let safeName = URL(fileURLWithPath: item.fileName).lastPathComponent
            let url = directory.appending(path: "Attachment — \(safeName)")
            #if os(iOS)
            try item.data.write(to: url, options: [.atomic, .completeFileProtection])
            #else
            try item.data.write(to: url, options: .atomic)
            #endif
            preview = url
        } catch {
            cleanPreview()
            previewFailed = true
        }
    }

    private func cleanPreview() {
        if let folder { try? FileManager.default.removeItem(at: folder) }
        folder = nil
    }
}
