import AVFoundation
import AudioToolbox
import Flutter
import UIKit

/// Audio cues of a cardio session and the screen-awake switch.
///   speak{text}     spoken step changes and "slow down / speed up" (other audio, such as music, is ducked while it speaks)
///   beep{final}     the countdown beeps at the end of a step (a lower sound for the last one)
///   keepAwake{on}   the screen does not lock during a session
final class CueAudioBridge: NSObject, AVSpeechSynthesizerDelegate {
  private let channel: FlutterMethodChannel
  private let synth = AVSpeechSynthesizer()

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "spotter/cue_audio", binaryMessenger: messenger)
    super.init()
    synth.delegate = self
    channel.setMethodCallHandler { [weak self] call, result in self?.handle(call, result) }
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "speak":
      speak(args["text"] as? String ?? "")
      result(true)
    case "beep":
      // 1103 and 1104 are the short "tink" and "tock" system sounds.
      AudioServicesPlaySystemSound((args["final"] as? Bool ?? false) ? 1104 : 1103)
      result(true)
    case "keepAwake":
      let on = args["on"] as? Bool ?? false
      DispatchQueue.main.async { UIApplication.shared.isIdleTimerDisabled = on; result(true) }
    case "stop":
      synth.stopSpeaking(at: .immediate)
      result(true)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func speak(_ text: String) {
    guard !text.isEmpty else { return }
    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers, .mixWithOthers])
    try? session.setActive(true)
    synth.stopSpeaking(at: .word)
    let u = AVSpeechUtterance(string: text)
    u.voice = AVSpeechSynthesisVoice(language: Locale.preferredLanguages.first ?? "en-US")
    u.rate = AVSpeechUtteranceDefaultSpeechRate
    synth.speak(u)
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }
}
