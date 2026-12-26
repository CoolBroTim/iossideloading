import AVFoundation
import Foundation

/// Synthesizes authentic 56k V.90 dial-up handshakes and classic OS sound effects procedurally with AVAudioEngine.
final class DialUpModemSynth {
    static let shared = DialUpModemSynth()

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let sampleRate: Double = 44100.0
    private var isConfigured = false
    private let queue = DispatchQueue(label: "com.timemachine99.audio")

    private init() {}

    private func ensureStarted() {
        if !isConfigured {
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try? session.setActive(true)

            let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            engine.mainMixerNode.outputVolume = 0.65
            isConfigured = true
        }
        if !engine.isRunning {
            try? engine.start()
        }
        if !player.isPlaying {
            player.play()
        }
    }

    func stopAll() {
        queue.async {
            if self.isConfigured {
                self.player.stop()
                self.player.play()
            }
        }
    }

    /// Plays a condensed ~2.6s 56k dial-up modem sequence (dial tone -> DTMF -> 2100Hz CED -> V.8bis chirps -> carrier hiss).
    func playDialUpHandshake(completion: (() -> Void)? = nil) {
        queue.async {
            self.ensureStarted()
            let duration = 2.6
            let frameCount = AVAudioFrameCount(self.sampleRate * duration)
            guard let format = AVAudioFormat(standardFormatWithSampleRate: self.sampleRate, channels: 1),
                  let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else {
                DispatchQueue.main.async { completion?() }
                return
            }
            buffer.frameLength = frameCount
            guard let samples = buffer.floatChannelData?[0] else { return }

            let dtmfPairs: [(Double, Double)] = [
                (770, 1336), // 5
                (770, 1336), // 5
                (770, 1336), // 5
                (941, 1336), // 0
                (697, 1209), // 1
                (852, 1477), // 9
                (852, 1477)  // 9
            ]
            var noiseState: UInt32 = 0x1999BEEF

            for i in 0..<Int(frameCount) {
                let t = Double(i) / self.sampleRate
                var v: Double = 0.0

                if t < 0.32 {
                    // US Dial Tone: 350 Hz + 440 Hz
                    v = 0.22 * (sin(2 * .pi * 350 * t) + sin(2 * .pi * 440 * t))
                } else if t < 1.02 {
                    // Rapid DTMF digits
                    let local = t - 0.32
                    let idx = Int(local / 0.10)
                    let within = local.truncatingRemainder(dividingBy: 0.10)
                    if idx < dtmfPairs.count && within < 0.068 {
                        let (f1, f2) = dtmfPairs[idx]
                        v = 0.22 * (sin(2 * .pi * f1 * t) + sin(2 * .pi * f2 * t))
                    }
                } else if t < 1.50 {
                    // 2100 Hz CED answer tone with classic 180-deg phase reversals every 0.15s
                    let phaseFlip = Int((t - 1.02) / 0.15) % 2 == 0 ? 1.0 : -1.0
                    v = 0.28 * phaseFlip * sin(2 * .pi * 2100 * t)
                } else if t < 1.98 {
                    // V.8bis dual-tone handshake warble (980 / 1180 / 1650 / 1850 Hz)
                    let seg = Int((t - 1.50) / 0.04)
                    let f = [980.0, 1650.0, 1180.0, 1850.0, 1300.0, 2100.0][seg % 6]
                    let mod = sin(2 * .pi * 32 * t)
                    v = 0.26 * sin(2 * .pi * (f + mod * 90) * t)
                } else {
                    // Carrier training broadband QAM static burst with clean fadeout
                    noiseState = noiseState &* 1664525 &+ 1013904223
                    let rnd = (Double(noiseState & 0xFFFF) / 32768.0) - 1.0
                    let carrier = sin(2 * .pi * 1800 * t)
                    let env = max(0.0, min(1.0, (duration - t) / 0.18))
                    v = 0.22 * env * (0.65 * rnd + 0.35 * carrier * rnd)
                }

                samples[i] = Float(v)
            }

            self.player.stop()
            self.player.play()
            self.player.scheduleBuffer(buffer, at: nil, options: []) {
                DispatchQueue.main.async {
                    completion?()
                }
            }
        }
    }

    func playClick(for os: RetroOS) {
        switch os {
        case .win98:
            playToneSequence([(1100, 0.018, 0.16), (620, 0.022, 0.10)])
        case .macOS9:
            playToneSequence([(880, 0.016, 0.18), (1320, 0.018, 0.14)])
        case .iPhoneOS1:
            playToneSequence([(1500, 0.014, 0.20), (900, 0.015, 0.12)])
        }
    }

    func playOSStartupChime(for os: RetroOS) {
        switch os {
        case .win98:
            // Warm synth chord homage
            playChord(frequencies: [261.63, 329.63, 392.00, 523.25], duration: 0.65)
        case .macOS9:
            // Classic resonant F-sharp major boot chime homage
            playChord(frequencies: [185.00, 277.18, 369.99, 466.16], duration: 0.75)
        case .iPhoneOS1:
            // Crisp two-step lock/unlock click
            playToneSequence([(1200, 0.02, 0.22), (0, 0.03, 0.0), (1850, 0.025, 0.22)])
        }
    }

    private func playToneSequence(_ tones: [(Double, Double, Double)]) {
        queue.async {
            self.ensureStarted()
            let totalDuration = tones.reduce(0.0) { $0 + $1.1 }
            let frameCount = AVAudioFrameCount(max(1.0, self.sampleRate * totalDuration))
            guard let format = AVAudioFormat(standardFormatWithSampleRate: self.sampleRate, channels: 1),
                  let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
                  let samples = buffer.floatChannelData?[0] else { return }
            buffer.frameLength = frameCount

            var offset = 0
            for (freq, dur, vol) in tones {
                let count = Int(self.sampleRate * dur)
                for j in 0..<count where (offset + j) < Int(frameCount) {
                    let t = Double(j) / self.sampleRate
                    let env = 1.0 - (Double(j) / Double(max(1, count)))
                    samples[offset + j] = freq > 0 ? Float(vol * env * sin(2 * .pi * freq * t)) : 0
                }
                offset += count
            }
            self.player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        }
    }

    private func playChord(frequencies: [Double], duration: Double) {
        queue.async {
            self.ensureStarted()
            let frameCount = AVAudioFrameCount(self.sampleRate * duration)
            guard let format = AVAudioFormat(standardFormatWithSampleRate: self.sampleRate, channels: 1),
                  let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
                  let samples = buffer.floatChannelData?[0] else { return }
            buffer.frameLength = frameCount

            for i in 0..<Int(frameCount) {
                let t = Double(i) / self.sampleRate
                let attack = min(1.0, t / 0.04)
                let decay = pow(max(0.0, 1.0 - t / duration), 1.6)
                var sum = 0.0
                for f in frequencies {
                    sum += sin(2 * .pi * f * t)
                }
                samples[i] = Float((sum / Double(frequencies.count)) * 0.28 * attack * decay)
            }
            self.player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        }
    }
}
