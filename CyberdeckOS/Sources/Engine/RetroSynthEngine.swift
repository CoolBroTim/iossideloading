import AVFoundation
import Foundation

/// Low-latency polyphonic 8-voice chiptune synthesizer driven by AVAudioSourceNode.
final class RetroSynthEngine {
    static let shared = RetroSynthEngine()

    private struct Voice {
        var active: Bool = false
        var frequency: Double = 440
        var phase: Double = 0
        var remainingSamples: Int = 0
        var totalSamples: Int = 1
        var wave: Int32 = 0 // 0=square, 1=triangle, 2=saw, 3=sine, 4=noise
        var volume: Float = 0.25
        var lfsr: UInt32 = 0xACE1
    }

    private let sampleRate: Double = 44100.0
    private let engine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode?
    private var voices: [Voice] = Array(repeating: Voice(), count: 8)
    private let lock = NSLock()
    private var isStarted = false
    var isMuted = false

    private init() {}

    func ensureStarted() {
        lock.lock()
        let already = isStarted
        lock.unlock()
        if already { return }

        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)

        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else { return }

        let node = AVAudioSourceNode(format: format) { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            guard let self = self else { return noErr }
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            guard let outBuf = abl.first?.mData?.assumingMemoryBound(to: Float.self) else { return noErr }

            self.lock.lock()
            let muted = self.isMuted
            let count = Int(frameCount)
            for i in 0..<count {
                if muted {
                    outBuf[i] = 0
                    continue
                }
                var mix: Float = 0
                for vIdx in 0..<self.voices.count {
                    if !self.voices[vIdx].active { continue }
                    let v = self.voices[vIdx]
                    let sample: Float
                    switch v.wave {
                    case 0: // Square
                        sample = v.phase < 0.5 ? 1.0 : -1.0
                    case 1: // Triangle
                        sample = Float(4.0 * abs(v.phase - 0.5) - 1.0)
                    case 2: // Sawtooth
                        sample = Float(2.0 * v.phase - 1.0)
                    case 3: // Sine
                        sample = Float(sin(v.phase * 2.0 * .pi))
                    default: // Retro LFSR Noise
                        let bit = ((self.voices[vIdx].lfsr >> 0) ^ (self.voices[vIdx].lfsr >> 2) ^ (self.voices[vIdx].lfsr >> 3) ^ (self.voices[vIdx].lfsr >> 5)) & 1
                        self.voices[vIdx].lfsr = (self.voices[vIdx].lfsr >> 1) | (bit << 15)
                        sample = (self.voices[vIdx].lfsr & 1) == 1 ? 0.8 : -0.8
                    }

                    let env = Float(v.remainingSamples) / Float(max(1, v.totalSamples))
                    mix += sample * v.volume * env

                    var nextPhase = v.phase + (v.frequency / self.sampleRate)
                    if nextPhase >= 1.0 { nextPhase -= 1.0 }
                    self.voices[vIdx].phase = nextPhase
                    self.voices[vIdx].remainingSamples -= 1
                    if self.voices[vIdx].remainingSamples <= 0 {
                        self.voices[vIdx].active = false
                    }
                }
                outBuf[i] = max(-0.85, min(0.85, mix))
            }
            self.lock.unlock()
            return noErr
        }

        self.sourceNode = node
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0.75
        do {
            try engine.start()
            lock.lock()
            isStarted = true
            lock.unlock()
        } catch {
            // Audio engine unavailable (e.g. simulator)
        }
    }

    func playSFX(freq: Double, duration: Double, wave: Int32, volume: Double) {
        ensureStarted()
        let clampedFreq = max(40.0, min(8000.0, freq))
        let clampedDur = max(0.01, min(1.5, duration))
        let clampedVol = Float(max(0.01, min(0.6, volume)))
        let totalSamples = max(1, Int(sampleRate * clampedDur))

        lock.lock()
        var slot = 0
        var minRem = Int.max
        for i in 0..<voices.count {
            if !voices[i].active {
                slot = i
                break
            }
            if voices[i].remainingSamples < minRem {
                minRem = voices[i].remainingSamples
                slot = i
            }
        }
        voices[slot] = Voice(
            active: true,
            frequency: clampedFreq,
            phase: 0,
            remainingSamples: totalSamples,
            totalSamples: totalSamples,
            wave: wave,
            volume: clampedVol,
            lfsr: UInt32.random(in: 1...0xFFFF)
        )
        lock.unlock()
    }

    func silenceAll() {
        lock.lock()
        for i in 0..<voices.count {
            voices[i].active = false
        }
        lock.unlock()
    }
}
