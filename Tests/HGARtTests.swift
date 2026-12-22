import XCTest
@testable import HGArt

final class HGARtTests: XCTestCase {
    func testTargetDecodingPreservesPhysicalWidth() throws {
        let data = Data(#"{"name":"test","imageUrl":"https://example.com/image.png","videoUrl":"https://example.com/video.mp4","physicalWidth":0.42}"#.utf8)
        let target = try JSONDecoder().decode(ARTarget.self, from: data)
        XCTAssertEqual(target.id, "test")
        XCTAssertEqual(target.name, "test")
        XCTAssertEqual(target.physicalWidth, 0.42, accuracy: 0.0001)
        XCTAssertNil(target.videoRevision)
        XCTAssertTrue(target.enabled)
    }

    func testTargetDecodingSupportsIdentityRevisionAndEnabledFields() throws {
        let data = Data(#"{"id":"stable-id","name":"test","imageUrl":"https://example.com/image.png","videoUrl":"https://example.com/video.mp4","physicalWidth":0.42,"videoRevision":"2","enabled":false}"#.utf8)
        let target = try JSONDecoder().decode(ARTarget.self, from: data)
        XCTAssertEqual(target.id, "stable-id")
        XCTAssertEqual(target.videoRevision, "2")
        XCTAssertFalse(target.enabled)
    }

    func testDisabledTargetsAreExcludedFromEnabledTargets() throws {
        let data = Data(#"{"targets":[{"id":"enabled","name":"Enabled","imageUrl":"https://example.com/enabled.png","videoUrl":"https://example.com/enabled.mp4","physicalWidth":0.42},{"id":"disabled","name":"Disabled","imageUrl":"https://example.com/disabled.png","videoUrl":"https://example.com/disabled.mp4","physicalWidth":0.42,"enabled":false}]}"#.utf8)
        let config = try JSONDecoder().decode(ARTargetsConfig.self, from: data)
        XCTAssertEqual(config.enabledTargets.map(\.id), ["enabled"])
    }
}
