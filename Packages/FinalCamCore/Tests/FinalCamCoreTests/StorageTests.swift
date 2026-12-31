import XCTest
@testable import FinalCamCore

final class VaultTests: XCTestCase {
    private var root: URL!
    private var vault: Vault!

    override func setUp() {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("vault-\(UUID().uuidString)")
        vault = Vault(root: root)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: root)
    }

    private func record(_ id: String, at seconds: TimeInterval) -> CaptureRecord {
        CaptureRecord(id: id, capturedAt: Date(timeIntervalSince1970: seconds), fileName: "original.heic",
                      size: PixelSize(width: 3024, height: 4032), byteCount: 1,
                      lens: .wide, zoom: 1, appBuild: "test")
    }

    func testListsNewestFirst() throws {
        try vault.add(Data([1]), as: record("a", at: 1_000))
        try vault.add(Data([2]), as: record("b", at: 2_000))
        XCTAssertEqual(vault.records(), [record("b", at: 2_000), record("a", at: 1_000)])
    }

    func testNeverOverwritesAShot() throws {
        let first = record("a", at: 1_000)
        try vault.add(Data([1]), as: first)
        XCTAssertThrowsError(try vault.add(Data([2]), as: record("a", at: 2_000))) { error in
            XCTAssertEqual(error as? VaultError, .alreadyExists)
        }
        XCTAssertEqual(try Data(contentsOf: vault.photoURL(first)), Data([1]))
    }

    func testDeleteRemovesOnlyThatShot() throws {
        try vault.add(Data([1]), as: record("a", at: 1_000))
        try vault.add(Data([2]), as: record("b", at: 2_000))
        try vault.delete(id: "a")
        XCTAssertEqual(vault.records().map(\.id), ["b"])
    }

    func testRejectsNamesThatLeaveTheVault() {
        XCTAssertThrowsError(try vault.delete(id: ".."))
        XCTAssertThrowsError(try vault.delete(id: "a/b"))
        XCTAssertThrowsError(try vault.add(Data([1]), as: record("", at: 1)))
    }

    func testIdentifiersSortByTime() {
        let early = CaptureRecord.makeID(date: Date(timeIntervalSince1970: 1_000), suffix: "z")
        let late = CaptureRecord.makeID(date: Date(timeIntervalSince1970: 1_001), suffix: "a")
        XCTAssertLessThan(early, late)
    }
}

final class EventLogTests: XCTestCase {
    func testKeepsOnlyTheNewestEntries() {
        let log = EventLog(capacity: 2)
        log.info("one")
        log.info("two")
        log.info("three")
        XCTAssertEqual(log.entries.map(\.message), ["two", "three"])
    }

    func testErrorsAreKeptWhenLoggingIsOff() {
        let log = EventLog()
        log.infoEnabled = false
        log.info("quiet")
        log.error("loud")
        XCTAssertEqual(log.entries.map(\.message), ["loud"])
    }

    func testEntriesSurviveARestart() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("log-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        EventLog(fileURL: url).error("saved")
        XCTAssertEqual(EventLog(fileURL: url).entries.map(\.message), ["saved"])
    }
}

final class PixelSizeTests: XCTestCase {
    func testPicksTheTwelveMegapixelSize() {
        let sizes = [PixelSize(width: 8064, height: 6048), PixelSize(width: 4032, height: 3024),
                     PixelSize(width: 5712, height: 4284)]
        XCTAssertEqual(PixelSize.closest(to: 12, in: sizes), PixelSize(width: 4032, height: 3024))
        XCTAssertNil(PixelSize.closest(to: 12, in: []))
    }

    func testPortraitOrientationSwapsSides() {
        let sensor = PixelSize(width: 4032, height: 3024)
        XCTAssertEqual(sensor.oriented(exifOrientation: 6), PixelSize(width: 3024, height: 4032))
        XCTAssertEqual(sensor.oriented(exifOrientation: 1), sensor)
    }
}
