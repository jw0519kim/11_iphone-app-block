import AVFoundation

/// YouTube(특히 쇼츠 자동재생)·Instagram 릴스 소리가 MindGate 화면 뒤에서 계속 나는 것을 막는다.
///
/// 원리: 다른 앱과 섞이지 않는(non-mixable) `.playback` 오디오 세션을 활성화하면
/// iOS가 다른 앱의 오디오 세션에 '중단(interruption)'을 보내고, YouTube/Instagram은 재생을 멈춘다.
/// (YouTube Premium 백그라운드 재생, PiP 재생도 같은 방식으로 중단된다.)
///
/// 해제할 때 `.notifyOthersOnDeactivation`을 주지 않는다 → YouTube가 자동으로 재생을 이어가지 않음.
enum AudioGuard {
    static func silenceOthers() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [])  // 옵션 없음 = 다른 앱 소리를 끊음
            try session.setActive(true)
        } catch {
            print("AudioGuard activate failed: \(error)")
        }
    }

    static func release() {
        try? AVAudioSession.sharedInstance().setActive(false)
    }
}
