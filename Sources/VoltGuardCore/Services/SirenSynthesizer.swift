import Foundation

/// Synthesizes crisp PCM WAV audio buffers in memory so VoltGuard works with zero
/// external audio asset dependencies and consistent loudness across built-in MacBook speakers.
public enum SirenSynthesizer {
    public static let sampleRate: Double = 44_100

    public static func makeAlarmWAV(profile: AlarmSoundProfile) -> Data {
        switch profile {
        case .emergencySiren:
            return synthesizeEmergencySiren()
        case .tacticalPulse:
            return synthesizeTacticalPulse()
        case .piercingAlert:
            return synthesizePiercingAlert()
        }
    }

    public static func makeConfirmationChimeWAV() -> Data {
        let duration: Double = 0.42
        let frameCount = Int(sampleRate * duration)
        var samples = [Int16](repeating: 0, count: frameCount)

        // Two-note crystalline upward fifth (C6 -> G6) with soft decay.
        let noteSplit = 0.14
        for i in 0..<frameCount {
            let t = Double(i) / sampleRate
            let isSecondNote = t >= noteSplit
            let localT = isSecondNote ? (t - noteSplit) : t
            let noteDuration = isSecondNote ? (duration - noteSplit) : noteSplit

            let freq = isSecondNote ? 1567.98 : 1046.50
            let attack = min(1.0, localT / 0.008)
            let decay = exp(-localT * (isSecondNote ? 9.5 : 14.0))
            let tailFade = localT > (noteDuration - 0.015) ? max(0.0, (noteDuration - localT) / 0.015) : 1.0

            let fundamental = sin(2.0 * .pi * freq * localT)
            let overtone = 0.25 * sin(2.0 * .pi * (freq * 2.0) * localT)
            let sample = (fundamental + overtone) * attack * decay * tailFade * 0.48

            samples[i] = floatToInt16(sample)
        }

        return encodeWAV(samples: samples, sampleRate: Int(sampleRate))
    }

    /// Dual-tone sweeping emergency siren (780 Hz <-> 1760 Hz) with rich harmonics
    /// calibrated for MacBook built-in speaker projection.
    private static func synthesizeEmergencySiren() -> Data {
        let duration: Double = 1.6
        let frameCount = Int(sampleRate * duration)
        var samples = [Int16](repeating: 0, count: frameCount)

        var phase1: Double = 0
        var phase2: Double = 0
        let dt = 1.0 / sampleRate

        for i in 0..<frameCount {
            let t = Double(i) * dt
            let cycle = t / duration
            // Smooth triangular/sinusoidal sweep for seamless looping
            let sweep = 0.5 - 0.5 * cos(2.0 * .pi * cycle)
            let freq1 = 780.0 + (1760.0 - 780.0) * sweep
            let freq2 = freq1 * 1.498 // dissonant fifth harmonic for urgency

            phase1 += 2.0 * .pi * freq1 * dt
            phase2 += 2.0 * .pi * freq2 * dt

            // Slight soft-clipping for maximum perceived loudness without harsh aliasing
            let raw = 0.65 * sin(phase1)
                + 0.28 * sin(phase2)
                + 0.16 * sin(phase1 * 2.0)
                + 0.10 * sin(phase1 * 3.0)
            let shaped = tanh(raw * 1.45) * 0.94

            samples[i] = floatToInt16(shaped)
        }

        return encodeWAV(samples: samples, sampleRate: Int(sampleRate))
    }

    /// Rapid high-contrast 3-pulse tactical klaxon pattern.
    private static func synthesizeTacticalPulse() -> Data {
        let duration: Double = 1.2
        let frameCount = Int(sampleRate * duration)
        var samples = [Int16](repeating: 0, count: frameCount)

        var phase: Double = 0
        let dt = 1.0 / sampleRate

        for i in 0..<frameCount {
            let t = Double(i) * dt
            let slot = t.truncatingRemainder(dividingBy: 0.30)
            let active = slot < 0.19 && t < 0.95

            let env: Double
            if active {
                let attack = min(1.0, slot / 0.006)
                let release = slot > 0.175 ? max(0.0, (0.19 - slot) / 0.015) : 1.0
                env = attack * release
            } else {
                env = 0.0
            }

            let freq = 1320.0 + 180.0 * sin(2.0 * .pi * 16.0 * t)
            phase += 2.0 * .pi * freq * dt

            let raw = 0.65 * sin(phase) + 0.35 * sin(phase * 1.5) + 0.22 * sin(phase * 2.0)
            let shaped = tanh(raw * 1.6) * env * 0.95

            samples[i] = floatToInt16(shaped)
        }

        return encodeWAV(samples: samples, sampleRate: Int(sampleRate))
    }

    /// Alternating high-frequency anti-theft alert (2150 Hz / 2850 Hz).
    private static func synthesizePiercingAlert() -> Data {
        let duration: Double = 0.80
        let frameCount = Int(sampleRate * duration)
        var samples = [Int16](repeating: 0, count: frameCount)

        var phase: Double = 0
        let dt = 1.0 / sampleRate

        for i in 0..<frameCount {
            let t = Double(i) * dt
            let step = Int(t / 0.10)
            let isHigh = step % 2 == 0
            let freq = isHigh ? 2680.0 : 1960.0

            let localT = t.truncatingRemainder(dividingBy: 0.10)
            let edge = min(1.0, localT / 0.004) * (localT > 0.094 ? max(0.0, (0.10 - localT) / 0.006) : 1.0)

            phase += 2.0 * .pi * freq * dt
            let raw = 0.72 * sin(phase) + 0.30 * sin(phase * 2.0) + 0.12 * sin(phase * 0.5)
            let shaped = tanh(raw * 1.5) * edge * 0.94

            samples[i] = floatToInt16(shaped)
        }

        return encodeWAV(samples: samples, sampleRate: Int(sampleRate))
    }

    private static func floatToInt16(_ value: Double) -> Int16 {
        let clamped = max(-1.0, min(1.0, value))
        return Int16(clamped * Double(Int16.max))
    }

    private static func encodeWAV(samples: [Int16], sampleRate: Int) -> Data {
        let channels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let byteRate = UInt32(sampleRate) * UInt32(channels) * UInt32(bitsPerSample / 8)
        let blockAlign = channels * (bitsPerSample / 8)
        let dataSize = UInt32(samples.count * MemoryLayout<Int16>.size)
        let chunkSize = 36 + dataSize

        var data = Data(capacity: Int(44 + dataSize))
        data.append(contentsOf: [0x52, 0x49, 0x46, 0x46]) // "RIFF"
        appendLittleEndian(&data, chunkSize)
        data.append(contentsOf: [0x57, 0x41, 0x56, 0x45]) // "WAVE"

        data.append(contentsOf: [0x66, 0x6D, 0x74, 0x20]) // "fmt "
        appendLittleEndian(&data, UInt32(16))
        appendLittleEndian(&data, UInt16(1)) // PCM
        appendLittleEndian(&data, channels)
        appendLittleEndian(&data, UInt32(sampleRate))
        appendLittleEndian(&data, byteRate)
        appendLittleEndian(&data, blockAlign)
        appendLittleEndian(&data, bitsPerSample)

        data.append(contentsOf: [0x64, 0x61, 0x74, 0x61]) // "data"
        appendLittleEndian(&data, dataSize)

        samples.withUnsafeBytes { rawBuffer in
            data.append(contentsOf: rawBuffer)
        }

        return data
    }

    private static func appendLittleEndian<T: FixedWidthInteger>(_ data: inout Data, _ value: T) {
        var le = value.littleEndian
        withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
    }
}
