import XCTest
@testable import ReplAI

final class CalendarServiceTests: XCTestCase {
    private let service = CalendarService()

    func testParseEventsFromValidJSON() throws {
        let json = """
        {
          "items": [
            {
              "summary": "Team Standup",
              "start": {"dateTime": "2026-04-20T09:00:00-07:00"},
              "end": {"dateTime": "2026-04-20T09:30:00-07:00"}
            },
            {
              "summary": "All-day event",
              "start": {"date": "2026-04-20"},
              "end": {"date": "2026-04-21"}
            }
          ]
        }
        """.data(using: .utf8)!

        let events = try service.parseEvents(from: json)
        XCTAssertEqual(events.count, 2)
        XCTAssertEqual(events[0].summary, "Team Standup")
        XCTAssertFalse(events[0].isAllDay)
        XCTAssertEqual(events[1].summary, "All-day event")
        XCTAssertTrue(events[1].isAllDay)
        XCTAssertEqual(events[1].startDisplay, "All day")
    }

    func testParseEventsEmptyItems() throws {
        let json = #"{"items": []}"#.data(using: .utf8)!
        let events = try service.parseEvents(from: json)
        XCTAssertTrue(events.isEmpty)
    }

    func testBuildCreateEventBody() throws {
        let body = service.buildCreateEventBody(
            title: "Coffee with Alice",
            start: ISO8601DateFormatter().date(from: "2026-04-20T10:00:00Z")!,
            end: ISO8601DateFormatter().date(from: "2026-04-20T10:30:00Z")!,
            description: "Catch up"
        )
        XCTAssertEqual(body["summary"] as? String, "Coffee with Alice")
        XCTAssertEqual(body["description"] as? String, "Catch up")
        XCTAssertNotNil(body["start"])
        XCTAssertNotNil(body["end"])
    }

    func testFormattedEventListForClaudeContext() throws {
        let events = [
            CalendarEvent(summary: "Standup", startDisplay: "9:00 AM", endDisplay: "9:30 AM", isAllDay: false, dateLabel: "Monday April 20"),
            CalendarEvent(summary: "Lunch", startDisplay: "12:00 PM", endDisplay: "1:00 PM", isAllDay: false, dateLabel: "Monday April 20")
        ]
        let formatted = service.formatForContext(events: events, date: "Monday April 20")
        XCTAssertTrue(formatted.contains("Monday April 20"))
        XCTAssertTrue(formatted.contains("Standup"))
        XCTAssertTrue(formatted.contains("9:00 AM"))
    }
}
