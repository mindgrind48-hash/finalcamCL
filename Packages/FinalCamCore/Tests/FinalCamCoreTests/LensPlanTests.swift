import XCTest
@testable import FinalCamCore

final class LensPlanTests: XCTestCase {
    private let plan = LensPlan(lenses: [
        PhysicalLens(kind: .telephoto, baseZoom: 4, maxDeviceZoom: 100, nativeCropFactors: [2]),
        PhysicalLens(kind: .ultraWide, baseZoom: 0.5, maxDeviceZoom: 100),
        PhysicalLens(kind: .wide, baseZoom: 1, maxDeviceZoom: 100, nativeCropFactors: [2])
    ])

    func testBaseZoomsFromATripleCamera() {
        let zooms = LensPlan.baseZooms(constituents: [.ultraWide, .wide, .telephoto],
                                       switchOverFactors: [2, 8], displayMultiplier: 0.5)
        XCTAssertEqual(zooms, [.ultraWide: 0.5, .wide: 1, .telephoto: 4])
    }

    func testEachButtonUsesItsOwnCamera() {
        XCTAssertEqual(plan.target(for: 0.5), ZoomTarget(lens: .ultraWide, deviceZoom: 1, displayZoom: 0.5))
        XCTAssertEqual(plan.target(for: 1), ZoomTarget(lens: .wide, deviceZoom: 1, displayZoom: 1))
        XCTAssertEqual(plan.target(for: 4), ZoomTarget(lens: .telephoto, deviceZoom: 1, displayZoom: 4))
        XCTAssertEqual(plan.target(for: 8), ZoomTarget(lens: .telephoto, deviceZoom: 2, displayZoom: 8))
    }

    func testZoomStaysWithinTheHardware() {
        XCTAssertEqual(plan.target(for: 0.1)?.displayZoom, 0.5)
        XCTAssertEqual(plan.target(for: 500)?.displayZoom, 40)
    }

    func testPinchDoesNotFlipCamerasOnABoundary() {
        XCTAssertEqual(plan.pinchTarget(for: 4.1, current: .wide)?.lens, .wide)
        XCTAssertEqual(plan.pinchTarget(for: 4.3, current: .wide)?.lens, .telephoto)
        XCTAssertEqual(plan.pinchTarget(for: 4.1, current: .telephoto)?.lens, .telephoto)
        XCTAssertEqual(plan.pinchTarget(for: 3.9, current: .telephoto)?.lens, .wide)
    }

    func testFourStopsWithHonestSources() {
        let stops = plan.stops()
        XCTAssertEqual(stops.map(\.label), ["0.5×", "1×", "4×", "8×"])
        XCTAssertEqual(stops.map(\.source), [.optical, .optical, .optical, .sensorCrop])
    }

    func testEightTimesIsDigitalWithoutANativeCrop() {
        let changed = plan.updating(.telephoto, maxDeviceZoom: 100, nativeCropFactors: [])
        XCTAssertEqual(changed.stops().last?.source, .digital)
    }

    func testMissingCameraIsUnavailable() {
        let small = LensPlan(lenses: [PhysicalLens(kind: .wide, baseZoom: 1, maxDeviceZoom: 5)])
        XCTAssertEqual(small.stops().map(\.isAvailable), [false, true, false, false])
        XCTAssertEqual(small.maxZoom, 5)
        XCTAssertEqual(small.startZoom(preferred: .tele, last: 2), 2)
    }

    func testActiveStopFollowsTheZoom() {
        XCTAssertEqual(plan.activeStop(for: 0.7), .ultraWide)
        XCTAssertEqual(plan.activeStop(for: 3.9), .main)
        XCTAssertEqual(plan.activeStop(for: 6), .tele)
        XCTAssertEqual(plan.activeStop(for: 20), .teleCrop)
    }

    func testStartZoomPrefersTheChosenButton() {
        XCTAssertEqual(plan.startZoom(preferred: .teleCrop, last: 1), 8)
        XCTAssertEqual(plan.startZoom(preferred: nil, last: 2.5), 2.5)
    }

    func testZoomLabels() {
        XCTAssertEqual(ZoomLabel.text(1.66), "1.7×")
        XCTAssertEqual(ZoomLabel.text(3.97), "4×")
        XCTAssertEqual(ZoomLabel.text(12.4), "12×")
    }
}
