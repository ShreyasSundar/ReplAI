import Foundation

struct CalendarEvent {
    let summary: String
    let startDisplay: String
    let endDisplay: String
    let isAllDay: Bool
    let dateLabel: String  // e.g. "May 15, 2026"
}

struct CalendarService {
    private let baseURL = "https://www.googleapis.com/calendar/v3/calendars/primary/events"

    func fetchEvents(startDate: Date, endDate: Date) async throws -> [CalendarEvent] {
        try await GoogleAuthService.shared.refreshAccessToken()
        let token = try await GoogleAuthService.shared.validAccessToken()
        let calendarIDs = try await fetchCalendarIDs(token: token)
        print("[CalendarService] Querying \(calendarIDs.count) calendar(s): \(calendarIDs)")
        var all: [CalendarEvent] = []
        for calendarID in calendarIDs {
            let events = try await fetchEventsFor(calendarID: calendarID, startDate: startDate, endDate: endDate, token: token)
            all.append(contentsOf: events)
        }
        return all
    }

    private func fetchCalendarIDs(token: String) async throws -> [String] {
        var request = URLRequest(url: URL(string: "https://www.googleapis.com/calendar/v3/users/me/calendarList")!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, _) = try await URLSession.shared.data(for: request)
        struct ListResponse: Decodable {
            struct Item: Decodable { let id: String; let selected: Bool? }
            let items: [Item]?
        }
        let list = try JSONDecoder().decode(ListResponse.self, from: data)
        return (list.items ?? []).filter { $0.selected != false }.map(\.id)
    }

    private func fetchEventsFor(calendarID: String, startDate: Date, endDate: Date, token: String) async throws -> [CalendarEvent] {
        let encoded = calendarID.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? calendarID
        let url = "https://www.googleapis.com/calendar/v3/calendars/\(encoded)/events"
        var components = URLComponents(string: url)!
        let formatter = ISO8601DateFormatter()
        components.queryItems = [
            .init(name: "timeMin", value: formatter.string(from: startDate)),
            .init(name: "timeMax", value: formatter.string(from: endDate)),
            .init(name: "singleEvents", value: "true"),
            .init(name: "orderBy", value: "startTime")
        ]
        var request = URLRequest(url: components.url!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, _) = try await URLSession.shared.data(for: request)
        return (try? parseEvents(from: data)) ?? []
    }

    func createEvent(title: String, start: Date, end: Date, description: String) async throws {
        try await GoogleAuthService.shared.refreshAccessToken()
        let token = try await GoogleAuthService.shared.validAccessToken()
        var request = URLRequest(url: URL(string: baseURL)!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(
            withJSONObject: buildCreateEventBody(title: title, start: start, end: end, description: description)
        )
        _ = try await URLSession.shared.data(for: request)
    }

    func parseEvents(from data: Data) throws -> [CalendarEvent] {
        struct Response: Decodable {
            struct Item: Decodable {
                struct TimeSlot: Decodable { let dateTime: String?; let date: String?; let timeZone: String? }
                let summary: String?
                let start: TimeSlot
                let end: TimeSlot
            }
            let items: [Item]?
        }
        let response = try JSONDecoder().decode(Response.self, from: data)
        return (response.items ?? []).map { item in
            let isAllDay = item.start.dateTime == nil
            let tz = item.start.timeZone ?? item.end.timeZone
            let startRaw = item.start.dateTime ?? item.start.date ?? "nil"
            let startFormatted = isAllDay ? "All day" : formatTime(item.start.dateTime ?? "", timeZoneID: tz)
            let dateLabel = formatDate(item.start.dateTime ?? item.start.date ?? "", timeZoneID: tz)
            print("[CalendarService] Event: '\(item.summary ?? "?")' start=\(startRaw) tz=\(tz ?? "nil") → \(startFormatted)")
            return CalendarEvent(
                summary: item.summary ?? "(No title)",
                startDisplay: startFormatted,
                endDisplay: isAllDay ? "" : formatTime(item.end.dateTime ?? "", timeZoneID: tz),
                isAllDay: isAllDay,
                dateLabel: dateLabel
            )
        }
    }

    func buildCreateEventBody(title: String, start: Date, end: Date, description: String) -> [String: Any] {
        let formatter = ISO8601DateFormatter()
        return [
            "summary": title,
            "description": description,
            "start": ["dateTime": formatter.string(from: start), "timeZone": TimeZone.current.identifier],
            "end": ["dateTime": formatter.string(from: end), "timeZone": TimeZone.current.identifier]
        ]
    }

    func formatForContext(events: [CalendarEvent], date: String) -> String {
        guard !events.isEmpty else { return "No events in requested range." }
        let lines = events.map { event in
            if event.isAllDay {
                return "- \(event.dateLabel): \(event.summary) (all day)"
            } else {
                return "- \(event.dateLabel): \(event.summary): \(event.startDisplay)–\(event.endDisplay)"
            }
        }
        return "Calendar events:\n" + lines.joined(separator: "\n")
    }

    private func formatDate(_ iso: String, timeZoneID: String? = nil) -> String {
        let parser = ISO8601DateFormatter()
        parser.formatOptions = [.withInternetDateTime]
        var date = parser.date(from: iso)
        if date == nil {
            // Try date-only format: "2026-04-27"
            let df = DateFormatter()
            df.dateFormat = "yyyy-MM-dd"
            df.timeZone = TimeZone(secondsFromGMT: 0)
            date = df.date(from: iso)
        }
        guard let date else { return iso }
        let display = DateFormatter()
        display.dateStyle = .medium
        display.timeStyle = .none
        if let tzID = timeZoneID, let tz = TimeZone(identifier: tzID) {
            display.timeZone = tz
        }
        return display.string(from: date)
    }

    private func formatTime(_ iso: String, timeZoneID: String? = nil) -> String {
        let parser = ISO8601DateFormatter()
        parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        // Also try without fractional seconds
        var date = parser.date(from: iso)
        if date == nil {
            parser.formatOptions = [.withInternetDateTime]
            date = parser.date(from: iso)
        }
        guard let date else { return iso }

        let display = DateFormatter()
        display.timeStyle = .short
        display.dateStyle = .none

        // Use the event's own timezone so India/etc. times show correctly
        if let tzID = timeZoneID, let tz = TimeZone(identifier: tzID) {
            display.timeZone = tz
            let abbr = tz.abbreviation(for: date) ?? tzID
            return "\(display.string(from: date)) \(abbr)"
        }

        // Fall back: extract UTC offset from ISO string itself (e.g. 2026-08-20T14:30:00+05:30)
        // Timezone sign appears after the time portion (index >= 19)
        let isoChars = Array(iso)
        if isoChars.count > 19 {
            let afterTime = String(isoChars.dropFirst(19))
            if let signRange = afterTime.range(of: "+") ?? afterTime.range(of: "-") {
                let sign = afterTime[signRange.lowerBound] == "+" ? 1 : -1
                let offsetStr = String(afterTime[signRange.lowerBound...])
                let parts = offsetStr.dropFirst().split(separator: ":").compactMap { Int($0) }
                if parts.count == 2 {
                    let seconds = sign * (parts[0] * 3600 + parts[1] * 60)
                    if let tz = TimeZone(secondsFromGMT: seconds) {
                        display.timeZone = tz
                        return "\(display.string(from: date)) GMT\(offsetStr)"
                    }
                }
            }
        }

        display.timeZone = TimeZone.current
        return display.string(from: date)
    }
}
