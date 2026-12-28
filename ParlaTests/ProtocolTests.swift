import Foundation
import XCTest
@testable import Parla

final class ProtocolTests: XCTestCase {
    func testPongCopiesClockAndSequence() throws {
        let start = Date().timeIntervalSince1970
        let ping = Data(#"{"type":"clock_sync_ping","seq":41,"t0":1797618300.23}"#.utf8)
        let pong = try XCTUnwrap(ClockSync.pong(for: ping, received: start))
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: pong) as? [String: Any])
        XCTAssertEqual(object["type"] as? String, "clock_sync_pong")
        XCTAssertEqual(object["t0"] as? Double, 1797618300.23)
        XCTAssertEqual(object["seq"] as? Int, 41)
        XCTAssertEqual(object["t1"] as? Double, start)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(object["t2"] as? Double), start)
        XCTAssertNil(ClockSync.pong(for: Data("{}".utf8), received: start))
    }

    func testFragmentsRequireConsecutiveIDsAndIndices() throws {
        var reader = EventReader()
        func part(_ index: Int, id: String = "a") throws -> Data {
            let text = index == 0 ? #"{"type":"session.output_transcript.delta","# : #""delta":" Hi"}"#
            return try JSONSerialization.data(withJSONObject: [
                "type": "message.part", "index": index, "id": id, "count": 2, "text": text
            ])
        }
        XCTAssertNil(reader.read(try part(1)))
        XCTAssertNil(reader.read(try part(0)))
        XCTAssertNil(reader.read(try part(1, id: "b")))
        XCTAssertNil(reader.read(try part(0)))
        XCTAssertEqual(reader.read(Data(#"{"type":"extra"}"#.utf8))?.type, "extra")
        XCTAssertNil(reader.read(try part(1)))
        XCTAssertNil(reader.read(try part(0)))
        XCTAssertEqual(reader.read(try part(1))?.delta, " Hi")
    }

    func testNestedErrorAndProviderLimit() {
        let nested = ServiceFailure(400, data: Data(#"{"error":{"code":"app_review_held"}}"#.utf8))
        XCTAssertEqual(nested.code, "app_review_held")
        let busy = ServiceFailure(429, data: Data(#"{"code":"capacity_unavailable","retry_after_seconds":12}"#.utf8))
        XCTAssertTrue(busy.issue.message.contains("12"))
        XCTAssertEqual(Issue.ending("content")?.message, Issue.ending("policy_violation")?.message)
    }

    func testSessionTicketRejectsWrongCredentialType() throws {
        XCTAssertThrowsError(try SessionTicket(token: "wrong").validated())
        XCTAssertEqual(try SessionTicket(token: "st_demo").validated(), "st_demo")
    }
}
