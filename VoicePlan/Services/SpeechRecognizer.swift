import Foundation
import AVFoundation
import Speech

@MainActor
@Observable
final class SpeechRecognizer {
    enum RecognizerError: LocalizedError {
        case notAuthorized
        case recognizerUnavailable
        case audioEngineFailed(String)

        var errorDescription: String? {
            switch self {
            case .notAuthorized:
                return "Chưa cấp quyền micro hoặc speech recognition. Vào Settings để bật."
            case .recognizerUnavailable:
                return "Speech recognizer không khả dụng cho ngôn ngữ này."
            case .audioEngineFailed(let message):
                return "Lỗi audio: \(message)"
            }
        }
    }

    var transcript: String = ""
    var isRecording: Bool = false
    var errorMessage: String?

    private var audioEngine: AVAudioEngine?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var speechRecognizer: SFSpeechRecognizer?

    init() {
        // Fallback chain: configured locale → device locale → en-US
        // Simulator often doesn't have vi-VN; real device does.
        let preferred = Locale(identifier: Config.speechLocale)
        let candidates: [Locale] = [
            preferred,
            Locale.current,
            Locale(identifier: "en-US")
        ]
        self.speechRecognizer = candidates
            .compactMap { SFSpeechRecognizer(locale: $0) }
            .first { $0.isAvailable } ?? SFSpeechRecognizer(locale: preferred)
    }

    func requestPermission() async -> Bool {
        let speechAuth = await withCheckedContinuation { (continuation: CheckedContinuation<SFSpeechRecognizerAuthorizationStatus, Never>) in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
        guard speechAuth == .authorized else { return false }

        #if os(iOS)
        return await AVAudioApplication.requestRecordPermission()
        #else
        return await withCheckedContinuation { cont in
            AVCaptureDevice.requestAccess(for: .audio) { granted in
                cont.resume(returning: granted)
            }
        }
        #endif
    }

    func startRecording() async {
        errorMessage = nil
        transcript = ""

        let granted = await requestPermission()
        guard granted else {
            errorMessage = RecognizerError.notAuthorized.errorDescription
            return
        }

        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            errorMessage = RecognizerError.recognizerUnavailable.errorDescription
            return
        }

        do {
            try configureAudioSession()
            try startAudioEngine(with: recognizer)
            isRecording = true
        } catch {
            errorMessage = error.localizedDescription
            stopRecording()
        }
    }

    func stopRecording() {
        guard isRecording else { return }
        audioEngine?.stop()
        audioEngine?.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionTask?.finish()
        recognitionRequest = nil
        recognitionTask = nil
        audioEngine = nil
        isRecording = false
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }

    private func configureAudioSession() throws {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .measurement, options: .duckOthers)
        try session.setActive(true, options: .notifyOthersOnDeactivation)
        #endif
        // macOS: AVAudioEngine reads from default input device directly; no session config needed.
    }

    private func startAudioEngine(with recognizer: SFSpeechRecognizer) throws {
        let engine = AVAudioEngine()
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.addsPunctuation = true  // iOS 16+ / macOS 13+; our targets (iOS 17, macOS 14) satisfy this

        let inputNode = engine.inputNode
        let recordingFormat = inputNode.outputFormat(forBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
            request.append(buffer)
        }

        engine.prepare()
        try engine.start()

        let task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                if let result {
                    self.transcript = result.bestTranscription.formattedString
                }
                if error != nil || (result?.isFinal ?? false) {
                    self.stopRecording()
                }
            }
        }

        self.audioEngine = engine
        self.recognitionRequest = request
        self.recognitionTask = task
    }
}
