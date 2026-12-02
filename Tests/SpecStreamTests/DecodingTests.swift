import Foundation
import XCTest
@testable import SpecStream

final class DecodingTests: XCTestCase {
    func testNullAndMissingFieldsDecode() throws {
        let json = #"{"page":"/data/grants","title":null,"rows":1097,"price_usd":null}"#
        let list = try JSONDecoder().decode(SpecStream.ReadyList.self, from: Data(json.utf8))
        XCTAssertEqual(list.page, "/data/grants")
        XCTAssertNil(list.title)
        XCTAssertNil(list.family)
        XCTAssertEqual(list.rows, 1097)
    }

    func testNoKeyThrowsBeforeAnyCall() async {
        let ss = SpecStream(apiKey: "")
        do {
            _ = try await ss.webSearch("x")
            XCTFail("expected noKey")
        } catch SpecStream.Failure.noKey {
        } catch {
            XCTFail("unexpected \(error)")
        }
    }

    func testLiveDialectsNeedNoKey() async throws {
        let dialects = try await SpecStream(apiKey: "").dialects()
        XCTAssertGreaterThanOrEqual(Set(dialects.compactMap(\.name)).count, 70)
        XCTAssertGreaterThanOrEqual(dialects.count, 78)
    }
}
