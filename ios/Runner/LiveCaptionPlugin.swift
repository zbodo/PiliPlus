import AVFoundation
import Flutter
import ReplayKit
import UIKit

/// Live-room captions: captures this app's own audio with ReplayKit
/// (`.audioApp`) and feeds it to an on-device speech recognizer.
final class LiveCaptionPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
  private static let channelName = "com.example.piliplus/live_caption"

  static func register(with registrar: FlutterPluginRegistrar) {
    let instance = LiveCaptionPlugin()
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(instance, channel: channel)
    FlutterEventChannel(name: channelName + "/events", binaryMessenger: registrar.messenger())
      .setStreamHandler(instance)
  }

  private var sink: FlutterEventSink?
  private var recognizer: CaptionRecognizer?
  private var capturing = false

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "start":
      let args = call.arguments as? [String: Any] ?? [:]
      let locale = Locale(identifier: args["locale"] as? String ?? "zh-CN")
      start(locale: locale, result: result)
    case "stop":
      stop()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func emit(_ payload: [String: Any]) {
    DispatchQueue.main.async { self.sink?(payload) }
  }

  private func start(locale: Locale, result: @escaping FlutterResult) {
    stop()
    let recognizer = makeCaptionRecognizer()
    self.recognizer = recognizer
    Task {
      do {
        try await recognizer.start(locale: locale) { [weak self] id, text, isFinal in
          self?.emit([
            "type": "caption", "id": id, "text": text, "isFinal": isFinal,
            "ts": Int(Date().timeIntervalSince1970 * 1000),
          ])
        }
      } catch CaptionError.denied {
        self.recognizer = nil
        result(FlutterError(code: "denied", message: "Speech permission denied", details: nil))
        return
      } catch {
        self.recognizer = nil
        result(FlutterError(code: "unsupported", message: "\(error)", details: nil))
        return
      }
      let recorder = RPScreenRecorder.shared()
      recorder.isMicrophoneEnabled = false
      recorder.startCapture(
        handler: { [weak self] sample, type, error in
          guard error == nil, type == .audioApp, let self else { return }
          guard let buffer = Self.pcmBuffer(from: sample) else { return }
          self.recognizer?.append(buffer)
        },
        completionHandler: { [weak self] error in
          DispatchQueue.main.async {
            if error != nil {
              self?.recognizer?.stop()
              self?.recognizer = nil
              result(FlutterError(code: "denied", message: "Screen capture denied", details: nil))
            } else {
              self?.capturing = true
              result(nil)
            }
          }
        }
      )
    }
  }

  private func stop() {
    recognizer?.stop()
    recognizer = nil
    if capturing {
      capturing = false
      RPScreenRecorder.shared().stopCapture { _ in }
    }
  }

  private static func pcmBuffer(from sample: CMSampleBuffer) -> AVAudioPCMBuffer? {
    guard CMSampleBufferDataIsReady(sample),
      let description = CMSampleBufferGetFormatDescription(sample),
      let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(description)
    else { return nil }
    var streamDescription = asbd.pointee
    guard let format = AVAudioFormat(streamDescription: &streamDescription) else { return nil }
    let frames = AVAudioFrameCount(CMSampleBufferGetNumSamples(sample))
    guard frames > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return nil }
    buffer.frameLength = frames
    let status = CMSampleBufferCopyPCMDataIntoAudioBufferList(
      sample, at: 0, frameCount: Int32(frames), into: buffer.mutableAudioBufferList)
    return status == noErr ? buffer : nil
  }
}
