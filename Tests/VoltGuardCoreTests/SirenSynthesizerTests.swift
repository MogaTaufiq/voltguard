import XCTest
@testable import VoltGuardCore

final class SirenSynthesizerTests: XCTestCase {
    func testAllAlarmProfilesGenerateValidPCM16WAVHeaders() {
        for profile in AlarmSoundProfile.allCases {
            let wav = SirenSynthesizer.makeAlarmWAV(profile: profile)
            XCTAssertGreaterThan(wav.count, 44, "WAV data should contain PCM samples for \(profile)")

            let riff = String(data: wav.subdata(in: 0..<4), encoding: .ascii)
            let wave = String(data: wav.subdata(in: 8..<12), encoding: .ascii)
            let fmt = String(data: wav.subdata(in: 12..<16), encoding: .ascii)
            let dataTag = String(data: wav.subdata(in: 36..<40), encoding: .ascii)

            XCTAssertEqual(riff, "RIFF")
            XCTAssertEqual(wave, "WAVE")
            XCTAssertEqual(fmt, "fmt ")
            XCTAssertEqual(dataTag, "data")
        }
    }

    func testConfirmationChimeGeneratesValidWAV() {
        let wav = SirenSynthesizer.makeConfirmationChimeWAV()
        XCTAssertGreaterThan(wav.count, 44)
        XCTAssertEqual(String(data: wav.subdata(in: 0..<4), encoding: .ascii), "RIFF")
        XCTAssertEqual(String(data: wav.subdata(in: 8..<12), encoding: .ascii), "WAVE")
    }
}

final class IncidentLogStoreTests: XCTestCase {
    func testPersistsAndTrimsIncidentHistory() {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("voltguard-test-\(UUID().uuidString)")
            .appendingPathComponent("incidents.json")
        defer {
            try? FileManager.default.removeItem(at: tempURL.deletingLastPathComponent())
        }

        let store = IncidentLogStore(fileURL: tempURL, maxEntries: 3)
        let events = (0..<5).map { idx in
            IncidentEvent(
                timestamp: Date(timeIntervalSince1970: 1_700_000_000 + Double(idx * 60)),
                kind: .armed,
                detail: "Event \(idx)"
            )
        }

        store.save(events)
        let loaded = store.load()

        XCTAssertEqual(loaded.count, 3)
        XCTAssertEqual(loaded.map(\.detail), ["Event 0", "Event 1", "Event 2"])
    }
}
