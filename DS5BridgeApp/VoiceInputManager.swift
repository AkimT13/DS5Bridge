import Foundation
import Speech
import AVFoundation

enum VoiceInputState: Equatable {
    case idle
    case requesting
    case listening
    case transcribed(String)
    case error(String)
}

@MainActor
class VoiceInputManager: ObservableObject {
    @Published var state: VoiceInputState = .idle
    @Published var liveTranscript: String = ""

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let audioEngine = AVAudioEngine()

    func startListening() {
        guard state == .idle else { return }
        state = .requesting

        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            DispatchQueue.main.async {
                guard let self else { return }
                guard status == .authorized else {
                    self.state = .error("Speech recognition not authorized")
                    return
                }
                AVCaptureDevice.requestAccess(for: .audio) { granted in
                    DispatchQueue.main.async {
                        if granted { self.beginRecognition() }
                        else { self.state = .error("Microphone access denied") }
                    }
                }
            }
        }
    }

    func stopListening() {
        audioEngine.stop()
        recognitionRequest?.endAudio()
        // isFinal doesn't always fire after endAudio — finalise immediately if we have a transcript
        if !liveTranscript.isEmpty, case .listening = state {
            state = .transcribed(liveTranscript)
        }
    }

    func reset() {
        stopListening()
        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest = nil
        liveTranscript = ""
        state = .idle
    }

    private func beginRecognition() {
        guard let recognizer, recognizer.isAvailable else {
            state = .error("Speech recognizer unavailable")
            return
        }

        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        guard let recognitionRequest else { return }
        recognitionRequest.shouldReportPartialResults = true

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            self?.recognitionRequest?.append(buffer)
        }

        do {
            audioEngine.prepare()
            try audioEngine.start()
        } catch {
            state = .error("Audio engine failed: \(error.localizedDescription)")
            return
        }

        state = .listening
        liveTranscript = ""

        recognitionTask = recognizer.recognitionTask(with: recognitionRequest) { [weak self] result, error in
            DispatchQueue.main.async {
                guard let self else { return }
                if let result {
                    self.liveTranscript = result.bestTranscription.formattedString
                    if result.isFinal {
                        self.audioEngine.stop()
                        inputNode.removeTap(onBus: 0)
                        self.state = .transcribed(self.liveTranscript)
                    }
                } else if let error {
                    // Ignore cancellation errors
                    let nsErr = error as NSError
                    if nsErr.code != 301 && nsErr.code != 203 {
                        self.state = .error(error.localizedDescription)
                    }
                }
            }
        }
    }
}
