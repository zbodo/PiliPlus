import AVFoundation
import Speech

protocol CaptionRecognizer: AnyObject {
  func start(locale: Locale, emit: @escaping (_ id: Int, _ text: String, _ isFinal: Bool) -> Void) async throws
  func append(_ buffer: AVAudioPCMBuffer)
  func stop()
}

enum CaptionError: Error {
  case unsupported
  case denied
}

func makeCaptionRecognizer() -> CaptionRecognizer {
  if #available(iOS 26.0, *) {
    return AnalyzerRecognizer()
  }
  return LegacyRecognizer()
}

@available(iOS 26.0, *)
final class AnalyzerRecognizer: CaptionRecognizer {
  private var analyzer: SpeechAnalyzer?
  private var builder: AsyncStream<AnalyzerInput>.Continuation?
  private var resultsTask: Task<Void, Never>?
  private var converter: AVAudioConverter?
  private var targetFormat: AVAudioFormat?
  private let lock = NSLock()

  func start(locale: Locale, emit: @escaping (Int, String, Bool) -> Void) async throws {
    guard SpeechTranscriber.isAvailable else { throw CaptionError.unsupported }
    let supported = await SpeechTranscriber.supportedLocale(equivalentTo: locale)
    guard let supported else { throw CaptionError.unsupported }
    let transcriber = SpeechTranscriber(
      locale: supported,
      transcriptionOptions: [],
      reportingOptions: [.volatileResults, .fastResults],
      attributeOptions: []
    )
    if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
      try await request.downloadAndInstall()
    }
    targetFormat = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber])
    let analyzer = SpeechAnalyzer(modules: [transcriber])
    let (stream, builder) = AsyncStream<AnalyzerInput>.makeStream()
    self.analyzer = analyzer
    self.builder = builder
    resultsTask = Task {
      var utterance = 0
      do {
        for try await result in transcriber.results {
          let text = String(result.text.characters)
          emit(utterance, text, result.isFinal)
          if result.isFinal { utterance += 1 }
        }
      } catch {}
    }
    try await analyzer.start(inputSequence: stream)
  }

  func append(_ buffer: AVAudioPCMBuffer) {
    guard let target = targetFormat else { return }
    lock.lock()
    defer { lock.unlock() }
    var output = buffer
    if buffer.format != target {
      if converter == nil || converter?.inputFormat != buffer.format {
        converter = AVAudioConverter(from: buffer.format, to: target)
      }
      guard let converter else { return }
      let ratio = target.sampleRate / buffer.format.sampleRate
      let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 16
      guard let converted = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else { return }
      var supplied = false
      var error: NSError?
      converter.convert(to: converted, error: &error) { _, status in
        if supplied {
          status.pointee = .noDataNow
          return nil
        }
        supplied = true
        status.pointee = .haveData
        return buffer
      }
      guard error == nil else { return }
      output = converted
    }
    builder?.yield(AnalyzerInput(buffer: output))
  }

  func stop() {
    builder?.finish()
    builder = nil
    resultsTask?.cancel()
    resultsTask = nil
    let analyzer = self.analyzer
    self.analyzer = nil
    Task { await analyzer?.cancelAndFinishNow() }
  }
}

final class LegacyRecognizer: CaptionRecognizer {
  private var recognizer: SFSpeechRecognizer?
  private var request: SFSpeechAudioBufferRecognitionRequest?
  private var task: SFSpeechRecognitionTask?
  private var emit: ((Int, String, Bool) -> Void)?
  private var utterance = 0
  private var restartTimer: Timer?
  private var running = false
  private let queue = DispatchQueue(label: "live_caption.legacy")

  func start(locale: Locale, emit: @escaping (Int, String, Bool) -> Void) async throws {
    let status = await withCheckedContinuation { continuation in
      SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
    }
    guard status == .authorized else { throw CaptionError.denied }
    guard let recognizer = SFSpeechRecognizer(locale: locale),
      recognizer.isAvailable, recognizer.supportsOnDeviceRecognition
    else { throw CaptionError.unsupported }
    self.recognizer = recognizer
    self.emit = emit
    running = true
    queue.sync { beginRequest() }
    await MainActor.run {
      restartTimer = Timer.scheduledTimer(withTimeInterval: 50, repeats: true) { [weak self] _ in
        self?.queue.async { self?.rotate() }
      }
    }
  }

  private func beginRequest() {
    guard running, let recognizer else { return }
    let request = SFSpeechAudioBufferRecognitionRequest()
    request.shouldReportPartialResults = true
    request.requiresOnDeviceRecognition = true
    self.request = request
    let id = utterance
    task = recognizer.recognitionTask(with: request) { [weak self] result, error in
      guard let self else { return }
      if let result {
        let isFinal = result.isFinal
        self.emit?(id, result.bestTranscription.formattedString, isFinal)
        if isFinal {
          self.queue.async {
            if self.utterance == id { self.utterance += 1 }
            self.rotate(force: true)
          }
        }
      } else if error != nil {
        self.queue.async { self.rotate(force: true) }
      }
    }
  }

  private func rotate(force: Bool = false) {
    guard running else { return }
    request?.endAudio()
    task?.cancel()
    request = nil
    task = nil
    utterance += force ? 0 : 1
    beginRequest()
  }

  func append(_ buffer: AVAudioPCMBuffer) {
    queue.async { self.request?.append(buffer) }
  }

  func stop() {
    running = false
    restartTimer?.invalidate()
    restartTimer = nil
    queue.sync {
      request?.endAudio()
      task?.cancel()
      request = nil
      task = nil
    }
  }
}
