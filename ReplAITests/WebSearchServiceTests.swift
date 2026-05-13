import XCTest
@testable import ReplAI

final class WebSearchServiceTests: XCTestCase {
    private let service = WebSearchService()

    func testParseResultsFromValidJSON() throws {
        let json = """
        {
          "web": {
            "results": [
              {"title": "Best Italian in NYC", "url": "https://example.com", "description": "Top picks including Carbone."},
              {"title": "NYC Restaurant Guide", "url": "https://nytimes.com", "description": "Comprehensive guide."}
            ]
          }
        }
        """.data(using: .utf8)!

        let results = try service.parseResults(from: json)
        XCTAssertEqual(results.count, 2)
        XCTAssertEqual(results[0].title, "Best Italian in NYC")
        XCTAssertTrue(results[0].description.contains("Carbone"))
    }

    func testParseResultsEmptyReturnsEmpty() throws {
        let json = #"{"web": {"results": []}}"#.data(using: .utf8)!
        let results = try service.parseResults(from: json)
        XCTAssertTrue(results.isEmpty)
    }

    func testFormatForContext() {
        let results = [
            SearchResult(title: "Carbone NYC", url: "https://carbone.com", description: "Famous Italian."),
            SearchResult(title: "Don Angie", url: "https://donangie.com", description: "Romantic spot.")
        ]
        let formatted = service.formatForContext(results, query: "best Italian NYC")
        XCTAssertTrue(formatted.contains("best Italian NYC"))
        XCTAssertTrue(formatted.contains("Carbone NYC"))
    }
}
