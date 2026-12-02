import AVFoundation

/// Optional: pause other audio while the journal screen is open. **Off by default.**
///
/// iOS has no way to stop only one specific app's audio. Activating a non-mixable `.playback`
/// session sends an interruption to *every* other app that is playing — YouTube/Instagram,
/// but also the music you're listening to on Bluetooth headphones.
/// So by default MindGate never touches the audio session at all, and your music keeps playing.
/// (YouTube and Instagram pause their own videos when MindGate comes to the front anyway;
/// only YouTube Premium background play / PiP keeps going.)
///
/// When the user turns the option on in Settings, the old behaviour applies: everything pauses,
/// and nothing (music included) resumes automatically afterwards.
enum AudioGuard {
    static var isEnabled: Bool {
        UserDefaults.standard.bool(forKey: Settings.pauseOtherAudioKey)   // false unless turned on
    }

    private static var active = false

    static func silenceOthers() {
        guard isEnabled else { return }   // default: leave other apps' audio alone
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [])  // no options = interrupts other audio
            try session.setActive(true)
            active = true
        } catch {
            print("AudioGuard activate failed: \(error)")
        }
    }

    static func release() {
        guard active else { return }      // never activated → nothing to undo
        active = false
        try? AVAudioSession.sharedInstance().setActive(false)
    }
}
