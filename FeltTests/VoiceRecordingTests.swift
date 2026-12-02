import AVFAudio
import Foundation
import Testing
import UniformTypeIdentifiers
@testable import Felt

struct VoiceRecordingTests {
    @Test func recordingRequiresSpaceAndUsesOnlyTheRemainingBudget() throws {
        let emptyDuration = try #require(VoiceRecordingBudget.duration(
            remainingBytes: JournalAttachment.remainingBytes(after: nil)))
        let large = try #require(VoiceRecordingBudget.duration(remainingBytes: 500_000))
        let small = try #require(VoiceRecordingBudget.duration(remainingBytes: 80_000))

        #expect(emptyDuration > large && large > small)
        #expect(VoiceRecordingBudget.duration(remainingBytes: 1_024) == nil)
        #expect(VoiceRecordingBudget.duration(remainingBytes: 0) == nil)
        #expect(VoiceRecordingBudget.duration(remainingBytes: -1) == nil)
    }

    @Test(arguments: [80_000, 500_000])
    func nearFullDraftCanKeepARecordingMadeWithTheBudgetedDuration(availableBytes: Int) throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let attachment = JournalAttachment(fileName: "Existing file", type: UTType.data.identifier,
                                           data: Data(count: JournalAttachment.byteLimit - availableBytes))
        let remaining = JournalAttachment.remainingBytes(after: [attachment])
        #expect(remaining == availableBytes)
        let duration = try #require(VoiceRecordingBudget.duration(remainingBytes: remaining))
        let url = directory.appending(path: "Voice note.m4a")
        try writeRecording(at: url, duration: duration)

        let voice = try JournalAttachment.file(at: url)
        let appended = try voice.appended(to: [attachment])
        #expect(appended.map(\.id) == [attachment.id, voice.id])
        #expect(try AVAudioFile(forReading: url).length > 0)
    }

    private func writeRecording(at url: URL, duration: TimeInterval) throws {
        // Encode audible synthetic input with the recorder's settings. The
        // fixture needs no microphone permission or local audio hardware.
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: VoiceRecordingBudget.sampleRate,
                                                channels: 1))
        let framesPerSecond = AVAudioFrameCount(format.sampleRate)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: framesPerSecond))
        buffer.frameLength = framesPerSecond
        let samples = try #require(buffer.floatChannelData?[0])
        for index in 0..<Int(framesPerSecond) {
            samples[index] = 0.4 * sin(2 * .pi * 440 * Float(index) / Float(format.sampleRate))
        }
        let file = try AVAudioFile(forWriting: url, settings: VoiceRecordingBudget.encoderSettings)
        for _ in 0..<Int(duration) { try file.write(from: buffer) }
    }
}
