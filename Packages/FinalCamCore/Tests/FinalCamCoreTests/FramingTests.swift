import XCTest
@testable import FinalCamCore

final class AspectRatioTests: XCTestCase {
    private let upright = PixelSize(width: 3024, height: 4032)
    private let sideways = PixelSize(width: 4032, height: 3024)

    func testAutoAndThreeByFourKeepTheWholeFrame() {
        XCTAssertEqual(AspectRatio.auto.crop(in: upright), CropRect(x: 0, y: 0, width: 3024, height: 4032))
        XCTAssertEqual(AspectRatio.portrait3x4.crop(in: upright).size, upright)
        XCTAssertEqual(AspectRatio.portrait3x4.crop(in: sideways).size, sideways)
    }

    func testCropsAreCentred() {
        XCTAssertEqual(AspectRatio.square.crop(in: upright),
                       CropRect(x: 0, y: 504, width: 3024, height: 3024))
        XCTAssertEqual(AspectRatio.portrait9x16.crop(in: upright),
                       CropRect(x: 378, y: 0, width: 2268, height: 4032))
        XCTAssertEqual(AspectRatio.landscape4x3.crop(in: upright),
                       CropRect(x: 0, y: 882, width: 3024, height: 2268))
        XCTAssertEqual(AspectRatio.landscape16x9.crop(in: upright),
                       CropRect(x: 0, y: 1165, width: 3024, height: 1701))
    }

    /// Held on its side, the screen's tall strip is a wide strip of the scene.
    func testASidewaysPhotoTurnsTheRatio() {
        XCTAssertEqual(AspectRatio.portrait9x16.crop(in: sideways).size, PixelSize(width: 4032, height: 2268))
        XCTAssertEqual(AspectRatio.landscape16x9.crop(in: sideways).size, PixelSize(width: 1701, height: 3024))
    }

    func testAnEmptySizeIsLeftAlone() {
        let nothing = PixelSize(width: 0, height: 0)
        XCTAssertEqual(AspectRatio.square.crop(in: nothing).size, nothing)
    }
}

final class ResolutionPlanTests: XCTestCase {
    private let rear = [PixelSize(width: 4032, height: 3024), PixelSize(width: 5712, height: 4284),
                        PixelSize(width: 8064, height: 6048)]

    func testNamesTheSizes() {
        XCTAssertEqual(rear.map { ResolutionPlan.name(of: $0) }, [12, 24, 48])
        XCTAssertEqual(ResolutionPlan.name(of: PixelSize(width: 4896, height: 3672)), 18)
    }

    func testTwentyFourNeedsApplePhotos() {
        let options = ResolutionPlan.options(sizes: rear, deviceZoom: 1)
        XCTAssertEqual(options.map(\.availability), [.available, .needsPhotoLibrary, .available])
    }

    func testHighResolutionNeedsTheLensAtItsOwnZoom() {
        let options = ResolutionPlan.options(sizes: rear, deviceZoom: 2)
        XCTAssertEqual(options.map(\.availability), [.available, .needsPhotoLibrary, .needsNativeZoom])
        XCTAssertEqual(ResolutionPlan.effective(wanted: 48, options: options)?.megapixels, 12)
    }

    func testTheWantedSizeIsUsedWhenItCanBe() {
        let options = ResolutionPlan.options(sizes: rear, deviceZoom: 1)
        XCTAssertEqual(ResolutionPlan.effective(wanted: 48, options: options)?.size, rear[2])
        XCTAssertEqual(ResolutionPlan.effective(wanted: 24, options: options)?.megapixels, 12)
    }

    func testASmallCameraStillOffersItsBest() {
        let small = [PixelSize(width: 1920, height: 1440), PixelSize(width: 3088, height: 2316)]
        let options = ResolutionPlan.options(sizes: small, deviceZoom: 1)
        XCTAssertEqual(options.map(\.size), [small[1]])
    }
}

final class FramingStorageTests: XCTestCase {
    func testReadsARecordFromPhaseOne() throws {
        let json = """
        {"id":"a","capturedAt":1000000,"fileName":"original.heic","size":{"width":3024,"height":4032},
         "byteCount":1,"lens":"wide","zoom":1,"appBuild":"0.1.0 (2)"}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        let record = try decoder.decode(CaptureRecord.self, from: Data(json.utf8))
        XCTAssertNil(record.aspect)
        XCTAssertEqual(record.crop.size, record.size)
    }

    func testRemembersTheChosenShape() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("vault-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let vault = Vault(root: root)
        let record = CaptureRecord(id: "a", capturedAt: Date(timeIntervalSince1970: 1), fileName: "original.heic",
                                   size: PixelSize(width: 3024, height: 4032), byteCount: 1,
                                   lens: .front, zoom: 1, appBuild: "test", aspect: .square)
        try vault.add(Data([1]), as: record)
        XCTAssertEqual(vault.records(), [record])
        XCTAssertEqual(vault.records().first?.crop.size, PixelSize(width: 3024, height: 3024))
    }
}

final class FrontPlanTests: XCTestCase {
    func testTheFrontCameraZoomsOnItsOwn() {
        let front = LensPlan.front(maxDeviceZoom: 16)
        XCTAssertEqual(front.target(for: 9), ZoomTarget(lens: .front, deviceZoom: 4, displayZoom: 4))
        XCTAssertEqual(front.target(for: 0.5)?.displayZoom, 1)
        XCTAssertEqual(front.pinchTarget(for: 2, current: .front)?.lens, .front)
    }
}
