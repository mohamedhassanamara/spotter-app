import AVFoundation
import Flutter

/// Spotter's voice (channel "spotter/speech"): AVSpeechSynthesizer with the best English voice on the device.
///
/// Audio: through headphones the session is `.playback` + `.duckOthers`, so music dips under the voice and comes back when
/// the session is released (never paused or stopped). Through the speaker (only when the person allowed it) the session
/// is `.ambient`: it mixes with music and the silent switch mutes it.
///
/// Methods: `voices` → [{id, name, language, quality(0 default, 1 enhanced, 2 premium)}], `bestVoice` → id,
/// `headphones` → Bool, `speak` {text, voice?, rate, pitch, volume, route: "headphones"|"speaker"}, `stop`.
/// Calls back `start`, `word` {location, length} and `done`.
final class SpeechBridge: NSObject, AVSpeechSynthesizerDelegate {
  private let channel: FlutterMethodChannel
  private let synth = AVSpeechSynthesizer()
  private var releaseWork: DispatchWorkItem?

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "spotter/speech", binaryMessenger: messenger)
    super.init()
    synth.delegate = self
    // The app manages the session itself (ducking, release).
    synth.usesApplicationAudioSession = true
    channel.setMethodCallHandler { [weak self] call, result in self?.handle(call, result) }
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "voices":
      result(Self.englishVoices().map { v in
        ["id": v.identifier, "name": v.name, "language": v.language, "quality": Self.quality(v)] as [String: Any]
      })
    case "bestVoice":
      result(Self.bestVoice()?.identifier)
    case "headphones":
      result(Self.headphonesConnected())
    case "speak":
      guard let args = call.arguments as? [String: Any], let text = args["text"] as? String else {
        result(FlutterError(code: "args", message: "text missing", details: nil))
        return
      }
      speak(text: text, args: args)
      result(true)
    case "stop":
      synth.stopSpeaking(at: .immediate)
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func speak(text: String, args: [String: Any]) {
    releaseWork?.cancel()
    let session = AVAudioSession.sharedInstance()
    let speaker = (args["route"] as? String) == "speaker"
    do {
      if speaker {
        try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
      } else {
        try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
      }
      try session.setActive(true)
    } catch {
      NSLog("SpeechBridge: audio session: \(error)")
    }
    if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
    let u = AVSpeechUtterance(string: text)
    let id = args["voice"] as? String
    u.voice = (id.flatMap { AVSpeechSynthesisVoice(identifier: $0) }) ?? Self.bestVoice()
    let rate = (args["rate"] as? Double) ?? 1
    u.rate = Float(min(max(Double(AVSpeechUtteranceDefaultSpeechRate) * rate, Double(AVSpeechUtteranceMinimumSpeechRate)), Double(AVSpeechUtteranceMaximumSpeechRate)))
    u.pitchMultiplier = Float(min(max((args["pitch"] as? Double) ?? 1, 0.5), 2))
    u.volume = Float(min(max((args["volume"] as? Double) ?? 1, 0), 1))
    u.preUtteranceDelay = 0.05
    synth.speak(u)
  }

  /// Hand the audio back: other apps return to full volume.
  private func releaseSession() {
    releaseWork?.cancel()
    let work = DispatchWorkItem { [weak self] in
      guard let self, !self.synth.isSpeaking else { return }
      try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
    }
    releaseWork = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
  }

  // MARK: AVSpeechSynthesizerDelegate

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
    channel.invokeMethod("start", arguments: nil)
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, willSpeakRangeOfSpeechString characterRange: NSRange, utterance: AVSpeechUtterance) {
    channel.invokeMethod("word", arguments: ["location": characterRange.location, "length": characterRange.length])
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
    channel.invokeMethod("done", arguments: nil)
    releaseSession()
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
    channel.invokeMethod("done", arguments: nil)
    releaseSession()
  }

  // MARK: Voices and route

  static func quality(_ v: AVSpeechSynthesisVoice) -> Int {
    switch v.quality {
    case .premium: return 2
    case .enhanced: return 1
    default: return 0
    }
  }

  /// English voices, without the novelty ones (Bubbles, Zarvox…) and Personal Voice.
  static func englishVoices() -> [AVSpeechSynthesisVoice] {
    AVSpeechSynthesisVoice.speechVoices().filter { v in
      v.language.hasPrefix("en") && !v.voiceTraits.contains(.isNoveltyVoice) && !v.voiceTraits.contains(.isPersonalVoice)
    }
  }

  /// Premium > enhanced > default; the person's own English locale first, then en-US, then any English.
  static func bestVoice() -> AVSpeechSynthesisVoice? {
    let preferred = Locale.preferredLanguages.first { $0.hasPrefix("en") } ?? "en-US"
    func rank(_ v: AVSpeechSynthesisVoice) -> Int {
      let lang = v.language == preferred ? 2 : (v.language == "en-US" ? 1 : 0)
      return quality(v) * 10 + lang
    }
    return englishVoices().max { rank($0) < rank($1) }
  }

  /// Wired or Bluetooth headphones / AirPods (not AirPlay speakers or a car).
  static func headphonesConnected() -> Bool {
    let ports: Set<AVAudioSession.Port> = [.headphones, .bluetoothA2DP, .bluetoothLE, .bluetoothHFP, .usbAudio]
    return AVAudioSession.sharedInstance().currentRoute.outputs.contains { ports.contains($0.portType) }
  }
}
