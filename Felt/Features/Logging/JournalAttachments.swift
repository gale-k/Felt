import AVFAudio
import PhotosUI
import QuickLook
import SwiftUI
import UniformTypeIdentifiers

struct JournalAttachments: View {
    @Binding var items: [JournalAttachment]?
    @Binding var recording: Bool
    var previewsRequireUnlock = false
    @State private var photo: PhotosPickerItem?
    @State private var importing = false
    @State private var authorising = false
    @State private var recorder: AVAudioRecorder?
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
                .disabled(authorising)
            }
            .buttonStyle(.borderless)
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
        .task(id: photo) {
            guard let selected = photo else { return }
            do {
                guard let data = try await selected.loadTransferable(type: Data.self) else {
                    throw JournalAttachment.Failure.invalidImage
                }
                guard !Task.isCancelled else { return }
                try append(JournalAttachment.photo(data))
            } catch {
                if !Task.isCancelled { self.error = error.localizedDescription }
            }
            if photo == selected { photo = nil }
        }
        .onDisappear { stopRecording() }
        .alert("Attachment couldn’t be added", isPresented: Binding(
            get: { error != nil }, set: { if !$0 { error = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(error ?? "")
        }
    }

    private func append(_ item: JournalAttachment) throws {
        let existing = items ?? []
        guard existing.reduce(0, { $0 + $1.data.count }) + item.data.count <= JournalAttachment.byteLimit else {
            throw JournalAttachment.Failure.tooLarge
        }
        items = existing + [item]
    }

    @MainActor
    private func startRecording() async {
        authorising = true
        // Keep the composer open while the permission prompt or recorder owns the input.
        recording = true
        defer { authorising = false }
        guard await AVAudioApplication.requestRecordPermission() else {
            recording = false
            error = "Allow microphone access in System Settings to record a voice note."
            return
        }
        guard recording else { return }
        let url = FileManager.default.temporaryDirectory.appending(path: "felt-voice-\(UUID()).m4a")
        do {
            #if os(iOS)
            try AVAudioSession.sharedInstance().setCategory(.record, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            #endif
            let audio = try AVAudioRecorder(url: url, settings: [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC), AVSampleRateKey: 24_000, AVNumberOfChannelsKey: 1
            ])
            guard audio.record() else { throw CocoaError(.fileWriteUnknown) }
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

    private func stopRecording() {
        recording = false
        guard let audio = recorder else { return }
        recorder = nil
        audio.stop()
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
        defer { try? FileManager.default.removeItem(at: audio.url) }
        do {
            let recorded = try JournalAttachment.file(at: audio.url)
            try append(JournalAttachment(fileName: "Voice note.m4a", type: UTType.mpeg4Audio.identifier, data: recorded.data))
        } catch {
            self.error = error.localizedDescription
        }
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
