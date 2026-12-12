import AVFoundation
import Foundation

/// Efeitos sonoros chiptune curtos (`60–140 ms`) sintetizados 100% em memória (zero MP3/WAV externos).
enum ChiptuneEffect: String, CaseIterable, Sendable {
    case tap
    case confirm
    case achievement
    case back
}

/// Sintetizador PCM chiptune opcional para o tema `.eightBit`.
/// - Desligado por padrão (`isEnabled == false`), persistido em `UserDefaults`.
/// - Usa `AVAudioSession.Category.ambient` para respeitar o modo silencioso e nunca pausar música/podcasts.
/// - Inicializa `AVAudioEngine` sob demanda apenas ao tocar um som (seguro em testes unitários).
@MainActor
final class ChiptuneSoundEngine {
    static let shared = ChiptuneSoundEngine()
    static let defaultsKey = "vitalpulse.eightbit.sound.enabled"

    private let defaults: UserDefaults
    private let sampleRate: Double = 44_100
    private var audioEngine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private var cachedBuffers: [ChiptuneEffect: AVAudioPCMBuffer] = [:]

    var isEnabled: Bool {
        didSet {
            defaults.set(isEnabled, forKey: Self.defaultsKey)
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if defaults.object(forKey: Self.defaultsKey) == nil {
            self.isEnabled = false
        } else {
            self.isEnabled = defaults.bool(forKey: Self.defaultsKey)
        }
    }

    /// Toca o efeito chiptune somente quando o tema `.eightBit` está ativo e o toggle está ligado.
    func play(_ effect: ChiptuneEffect, themeMode: AppThemeMode) {
        guard themeMode == .eightBit, isEnabled else { return }
        playIgnoringTheme(effect)
    }

    /// Toca imediatamente (usado apenas no feedback do próprio toggle quando habilitado no tema `.eightBit`).
    func playIgnoringTheme(_ effect: ChiptuneEffect) {
        guard isEnabled else { return }
        guard let buffer = buffer(for: effect) else { return }
        guard ensureEngineStarted() else { return }
        playerNode?.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        if playerNode?.isPlaying == false {
            playerNode?.play()
        }
    }

    // MARK: - Síntese PCM em Memória (Onda Quadrada / Triângulo + Envelope Suave)

    func buffer(for effect: ChiptuneEffect) -> AVAudioPCMBuffer? {
        if let cached = cachedBuffers[effect] {
            return cached
        }
        guard let built = Self.synthesizeBuffer(for: effect, sampleRate: sampleRate) else {
            return nil
        }
        cachedBuffers[effect] = built
        return built
    }

    nonisolated static func synthesizeBuffer(
        for effect: ChiptuneEffect,
        sampleRate: Double = 44_100
    ) -> AVAudioPCMBuffer? {
        enum Wave { case square, triangle }
        struct Note {
            let frequency: Double
            let durationSeconds: Double
            let wave: Wave
            let gain: Float
        }

        let notes: [Note]
        switch effect {
        case .tap:
            // 60 ms blip agudo suave
            notes = [
                Note(frequency: 880, durationSeconds: 0.030, wave: .square, gain: 0.14),
                Note(frequency: 1174.66, durationSeconds: 0.030, wave: .square, gain: 0.11)
            ]
        case .confirm:
            // 100 ms dupla nota de confirmação RPG (C5 → G5)
            notes = [
                Note(frequency: 523.25, durationSeconds: 0.045, wave: .square, gain: 0.14),
                Note(frequency: 783.99, durationSeconds: 0.055, wave: .triangle, gain: 0.16)
            ]
        case .achievement:
            // 140 ms arpejo curto de 3 notas (C5 → E5 → C6)
            notes = [
                Note(frequency: 523.25, durationSeconds: 0.045, wave: .square, gain: 0.14),
                Note(frequency: 659.25, durationSeconds: 0.045, wave: .square, gain: 0.14),
                Note(frequency: 1046.50, durationSeconds: 0.050, wave: .triangle, gain: 0.16)
            ]
        case .back:
            // 85 ms descendente discreto (E5 → B4)
            notes = [
                Note(frequency: 659.25, durationSeconds: 0.040, wave: .triangle, gain: 0.14),
                Note(frequency: 493.88, durationSeconds: 0.045, wave: .triangle, gain: 0.12)
            ]
        }

        let totalDuration = notes.reduce(0.0) { $0 + $1.durationSeconds }
        let totalFrames = AVAudioFrameCount((totalDuration * sampleRate).rounded())
        guard totalFrames > 0,
              let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: totalFrames) else {
            return nil
        }

        buffer.frameLength = totalFrames
        guard let channel = buffer.floatChannelData?[0] else { return nil }

        var frameCursor = 0
        for note in notes {
            let noteFrames = max(1, Int((note.durationSeconds * sampleRate).rounded()))
            let fadeFrames = max(1, min(noteFrames / 4, Int(0.006 * sampleRate)))
            for i in 0..<noteFrames where frameCursor < Int(totalFrames) {
                let t = Double(i) / sampleRate
                let phase = (t * note.frequency).truncatingRemainder(dividingBy: 1.0)
                let rawSample: Float
                switch note.wave {
                case .square:
                    // Onda quadrada 25% duty cycle (som NES clássico mais macio)
                    rawSample = phase < 0.25 ? 1.0 : -1.0
                case .triangle:
                    rawSample = Float(4.0 * abs(phase - 0.5) - 1.0)
                }

                // Envelope attack/release suave para eliminar estalos
                let env: Float
                if i < fadeFrames {
                    env = Float(i) / Float(fadeFrames)
                } else if i > noteFrames - fadeFrames {
                    env = Float(max(0, noteFrames - i)) / Float(fadeFrames)
                } else {
                    env = 1.0
                }

                channel[frameCursor] = rawSample * note.gain * env
                frameCursor += 1
            }
        }
        return buffer
    }

    // MARK: - AVAudioSession (.ambient) & AVAudioEngine sob demanda

    private func ensureEngineStarted() -> Bool {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, options: [.mixWithOthers])
            try session.setActive(true, options: [])
        } catch {
            return false
        }

        if audioEngine == nil {
            let engine = AVAudioEngine()
            let node = AVAudioPlayerNode()
            engine.attach(node)
            if let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) {
                engine.connect(node, to: engine.mainMixerNode, format: format)
            }
            audioEngine = engine
            playerNode = node
        }

        guard let engine = audioEngine else { return false }
        if !engine.isRunning {
            do {
                try engine.start()
            } catch {
                return false
            }
        }
        return true
    }
}
