import AVFoundation

/// Stops YouTube (especially Shorts autoplay) / Instagram Reels audio from playing behind MindGate.
///
/// How: activating a non-mixable `.playback` audio session makes iOS send an interruption
/// to other apps' audio sessions, so YouTube/Instagram pause playback
/// (also covers YouTube Premium background play and PiP).
///
/// On release we do NOT pass `.notifyOthersOnDeactivation`, so YouTube won't auto-resume.
enum AudioGuard {
    static func silenceOthers() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [])  // no options = interrupts other audio
            try session.setActive(true)
        } catch {
            print("AudioGuard activate failed: \(error)")
        }
    }

    static func release() {
        try? AVAudioSession.sharedInstance().setActive(false)
    }
}
