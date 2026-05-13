import Foundation

struct APIResponse {
    let stopReason: String
    let textContent: String?
    let toolCalls: [ToolCall]
    let rawContentBlocks: [[String: Any]]
}

struct ToolCall {
    let id: String
    let name: String
    let inputJSON: [String: Any]
}

actor ClaudeService {
    private let apiURL = URL(string: "https://api.anthropic.com/v1/messages")!
    private let model = "claude-sonnet-4-6"
    private let appGroup = "group.com.PersonalAI.ReplAI"

    var onProgress: ((String) -> Void)?

    func setProgressCallback(_ callback: @escaping (String) -> Void) {
        onProgress = callback
    }

    func triage(
        messages: [ConversationMessage],
        profile: UserProfileDTO,
        contact: ContactDTO?,
        existingTopics: [String] = [],
        card: ThreadContextCardDTO? = nil
    ) async throws -> TriageResult {
        let transcript = ConversationMessage.formatTranscript(messages)
        let systemPrompt = buildSystemPrompt(profile: profile, contact: contact, existingTopics: existingTopics, card: card)

        let key = apiKey()
        guard !key.isEmpty else { throw ClaudeError.missingApiKey }

        var apiMessages: [[String: Any]] = [
            [
                "role": "user",
                "content": "Triage this message thread. Return ONLY valid JSON when done — no markdown, no preamble.\n\nTHREAD:\n\(transcript)"
            ]
        ]

        while true {
            let body: [String: Any] = [
                "model": model,
                "max_tokens": 2048,
                "system": [
                    ["type": "text", "text": systemPrompt, "cache_control": ["type": "ephemeral"]]
                ],
                "tools": buildToolDefinitions(),
                "messages": apiMessages
            ]

            var request = URLRequest(url: apiURL)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue(key, forHTTPHeaderField: "x-api-key")
            request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
            request.setValue("prompt-caching-2024-07-31", forHTTPHeaderField: "anthropic-beta")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)

            let (data, response) = try await URLSession.shared.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                let bodyStr = String(data: data, encoding: .utf8) ?? "(unreadable)"
                print("[ClaudeService] HTTP \(code): \(bodyStr)")
                throw ClaudeError.apiError(statusCode: code)
            }

            let parsed = try parseAPIResponse(data: data)

            if parsed.stopReason == "end_turn" {
                guard let text = parsed.textContent else { throw ClaudeError.parseError }
                return try parseTriageJSON(from: text)
            }

            apiMessages.append(["role": "assistant", "content": parsed.rawContentBlocks])

            var toolResultContent: [[String: Any]] = []
            for toolCall in parsed.toolCalls {
                let result = await executeTool(toolCall)
                toolResultContent.append([
                    "type": "tool_result",
                    "tool_use_id": toolCall.id,
                    "content": result
                ])
            }
            apiMessages.append(["role": "user", "content": toolResultContent])
        }
    }

    // MARK: - Tool Execution

    private func executeTool(_ call: ToolCall) async -> String {
        #if REPLAI_EXTENSION
        return "Tool not available in Share Extension."
        #else
        switch call.name {
        case "check_calendar":
            onProgress?("Checking your calendar…")
            return await executeCheckCalendar(input: call.inputJSON)
        case "create_calendar_event":
            onProgress?("Adding to your calendar…")
            return await executeCreateCalendarEvent(input: call.inputJSON)
        case "web_search":
            onProgress?("Searching the web…")
            return await executeWebSearch(input: call.inputJSON)
        case "search_gmail":
            onProgress?("Searching your inbox…")
            return await executeSearchGmail(input: call.inputJSON)
        default:
            return "Unknown tool: \(call.name)"
        }
        #endif
    }

    #if !REPLAI_EXTENSION
    private func executeCheckCalendar(input: [String: Any]) async -> String {
        guard let startStr = input["start_date"] as? String,
              let endStr = input["end_date"] as? String else {
            return "CALENDAR_ERROR: Missing date parameters. Do not assume availability — tell the user the calendar check failed."
        }

        func localMidnight(from dateStr: String) -> Date? {
            let parts = dateStr.split(separator: "-").compactMap { Int($0) }
            guard parts.count == 3 else { return nil }
            var comps = DateComponents()
            comps.year = parts[0]; comps.month = parts[1]; comps.day = parts[2]
            comps.hour = 0; comps.minute = 0; comps.second = 0
            return Calendar.current.date(from: comps)
        }

        guard let startDay = localMidnight(from: startStr),
              let endDay = localMidnight(from: endStr),
              let end = Calendar.current.date(byAdding: DateComponents(day: 1, second: -1), to: endDay) else {
            return "CALENDAR_ERROR: Could not parse dates '\(startStr)' or '\(endStr)'. Do not assume availability."
        }

        do {
            let events = try await CalendarService().fetchEvents(startDate: startDay, endDate: end)
            let formatter = DateFormatter()
            formatter.dateFormat = "MMMM d, yyyy"
            let label = formatter.string(from: startDay)
            print("[CalendarTool] Fetched \(events.count) events for \(label)")
            return CalendarService().formatForContext(events: events, date: label)
        } catch {
            print("[CalendarTool] Fetch failed: \(error)")
            return "CALENDAR_ERROR: Could not fetch calendar — \(error.localizedDescription). Do not assume the user is free. Tell them you couldn't check their calendar."
        }
    }

    private func executeCreateCalendarEvent(input: [String: Any]) async -> String {
        let isoParser = ISO8601DateFormatter()
        guard let title = input["title"] as? String,
              let startStr = input["start"] as? String,
              let endStr = input["end"] as? String,
              let start = isoParser.date(from: startStr),
              let end = isoParser.date(from: endStr) else {
            return "Invalid event parameters."
        }
        let description = input["description"] as? String ?? ""
        do {
            try await CalendarService().createEvent(title: title, start: start, end: end, description: description)
            return "Event '\(title)' created successfully."
        } catch {
            return "Could not create event: \(error.localizedDescription)"
        }
    }

    private func executeWebSearch(input: [String: Any]) async -> String {
        guard let query = input["query"] as? String else { return "Missing query." }
        do {
            let results = try await WebSearchService().search(query: query)
            return WebSearchService().formatForContext(results, query: query)
        } catch {
            return "Search failed: \(error.localizedDescription)"
        }
    }

    private func executeSearchGmail(input: [String: Any]) async -> String {
        guard let query = input["query"] as? String else { return "Missing query." }
        print("[GmailTool] Query: \(query)")
        do {
            let messages = try await GmailService().searchMessages(query: query)
            return GmailService().formatForContext(messages)
        } catch {
            return "Gmail search failed: \(error.localizedDescription)"
        }
    }
    #endif

    // MARK: - Parsing (exposed for testing)

    func parseAPIResponse(data: Data) throws -> APIResponse {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let stopReason = json["stop_reason"] as? String,
              let contentBlocks = json["content"] as? [[String: Any]] else {
            throw ClaudeError.parseError
        }

        var textContent: String?
        var toolCalls: [ToolCall] = []

        for block in contentBlocks {
            if let type = block["type"] as? String {
                if type == "text", let text = block["text"] as? String {
                    textContent = text
                } else if type == "tool_use",
                          let id = block["id"] as? String,
                          let name = block["name"] as? String,
                          let inputRaw = block["input"] as? [String: Any] {
                    toolCalls.append(ToolCall(id: id, name: name, inputJSON: inputRaw))
                }
            }
        }

        return APIResponse(stopReason: stopReason, textContent: textContent,
                           toolCalls: toolCalls, rawContentBlocks: contentBlocks)
    }

    func parseTriageJSON(from text: String) throws -> TriageResult {
        struct TriageJSON: Decodable {
            let summary: String
            let urgency: String
            let topics: [String]
            let drafts: [DraftReply]
            let contextUpdate: ContextUpdate?

            enum CodingKeys: String, CodingKey {
                case summary, urgency, topics, drafts
                case contextUpdate = "context_update"
            }

            init(from decoder: Decoder) throws {
                let c = try decoder.container(keyedBy: CodingKeys.self)
                summary = try c.decode(String.self, forKey: .summary)
                urgency = try c.decode(String.self, forKey: .urgency)
                topics = (try? c.decode([String].self, forKey: .topics)) ?? []
                drafts = try c.decode([DraftReply].self, forKey: .drafts)
                contextUpdate = try? c.decode(ContextUpdate.self, forKey: .contextUpdate)
            }
        }

        var cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)

        // Strip markdown fences
        if cleaned.hasPrefix("```") {
            cleaned = cleaned
                .replacingOccurrences(of: "```json", with: "")
                .replacingOccurrences(of: "```", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }

        // Extract first {...} block in case Claude added surrounding text
        if let start = cleaned.firstIndex(of: "{"), let end = cleaned.lastIndex(of: "}"), start <= end {
            cleaned = String(cleaned[start...end])
        }

        guard let jsonData = cleaned.data(using: .utf8) else { throw ClaudeError.parseError }
        let triage: TriageJSON
        do { triage = try JSONDecoder().decode(TriageJSON.self, from: jsonData) }
        catch { throw ClaudeError.parseError }

        return TriageResult(
            summary: triage.summary,
            urgency: UrgencyLevel(rawValue: triage.urgency) ?? .medium,
            topics: triage.topics,
            drafts: triage.drafts,
            contextUpdate: triage.contextUpdate
        )
    }

    // Internal — exposed for testing
    func buildSystemPrompt(
        profile: UserProfileDTO,
        contact: ContactDTO?,
        existingTopics: [String] = [],
        card: ThreadContextCardDTO? = nil
    ) -> String {
        let now = Date()
        let today = ISO8601DateFormatter().string(from: now).prefix(10) // "YYYY-MM-DD"
        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "h:mm a"
        timeFormatter.timeZone = TimeZone.current
        let tzName = TimeZone.current.identifier
        let currentTime = timeFormatter.string(from: now)
        var prompt = """
        You are a messaging assistant for \(profile.name). You have access to tools to check their calendar, search their Gmail, and search the web.

        TODAY'S DATE AND TIME: \(today), \(currentTime) (\(tzName)) — use this for any time-related questions and when calling check_calendar or create_calendar_event. Do not guess times in other timezones without converting from this reference time.

        USER PROFILE:
        - Default tone: \(profile.defaultTone.rawValue)
        - Casual sign-off: \(profile.casualSignOff)
        - Formal sign-off: \(profile.formalSignOff)
        - Never commit to: \(profile.neverCommitTo.isEmpty ? "nothing specified" : profile.neverCommitTo.joined(separator: ", "))
        - Additional context: \(profile.additionalContext.isEmpty ? "none" : profile.additionalContext)
        """

        if let contact {
            prompt += """

        CONTACT:
        - Name: \(contact.name)
        - Relationship: \(contact.relationship)
        - Preferred tone: \(contact.preferredTone.rawValue)
        - Notes: \(contact.notes.isEmpty ? "none" : contact.notes)
        - Known topics: \(existingTopics.isEmpty ? "none yet" : existingTopics.joined(separator: ", "))
        """
        }

        prompt += """

        THREAD FORMAT: "Them: ..." = messages from the contact; "Me: ..." = messages from \(profile.name). Messages appear in chronological order — the first lines are oldest, the last lines are most recent.

        WHEN TO USE TOOLS:
        - check_calendar: message asks about availability, scheduling, or meeting times
        - create_calendar_event: only when user is explicitly agreeing to schedule something
        - web_search: message references a restaurant, business, place, or requires current info
        - search_gmail: message asks for details likely in prior emails ("what was the address?", "when does my flight land?"). Use Gmail operators (from:, subject:) — never plain natural language queries. When reporting times found in emails, always include the full date and specify whether the time is local to the destination or departure city. If search results mention "attached" tickets or PDFs with no body content, tell the user the details are in an attachment you can't read — don't keep retrying searches.
        If no tool is needed, skip straight to the JSON output.

        RECENCY RULES:
        - Weight recent messages heavily. The last 2-3 exchanges are what matter most for the summary, urgency, and drafts.
        - Treat older messages as background context only. Don't surface or react to them unless a recent message explicitly references them.
        - Urgency should reflect the current state of the thread, not something from much earlier that has since been resolved or moved past.

        DRAFT WRITING RULES — apply every time, no exceptions:
        1. BRIEF BY DEFAULT. Replies should be short — 1-3 sentences max. Match the length of the incoming message. If they sent two words, don't send two paragraphs.
        2. MOVE FORWARD. Never restate or summarize what was just said. Skip phrases like "Thanks for letting me know" or "Got it, that makes sense." Every sentence must add something new or advance the conversation.
        3. FIND THE GAP. Read what they sent carefully. Is there an important question \(profile.name) hasn't asked but should — to clarify next steps, timing, expectations, or needs? If yes, include it naturally in the draft.
        4. NOTHING TO ADD? If the message is informational and no useful response exists, write a short warm acknowledgement — 1 sentence with an appropriate emoji. Or, if the relationship and tone allow it, a light witty reply. Never forced, never rude.
        5. NEVER OVER-COMMIT. Do not commit to: \(profile.neverCommitTo.isEmpty ? "nothing specified" : profile.neverCommitTo.joined(separator: ", ")).

        After any tool calls (or immediately if no tools needed), return ONLY this JSON, no markdown fences:
        {
          "summary": "one sentence describing what the thread is about and any action needed",
          "urgency": "high|medium|low",
          "topics": ["topic1", "topic2"],
          "drafts": [
            {"style": "direct", "text": "..."},
            {"style": "casual", "text": "..."},
            {"style": "witty", "text": "..."}
          ]
        }

        topics: 1-3 short noun phrases describing this conversation. Saved for future context with this contact.
        drafts: exactly 3 options, in this order: direct first (efficient, no filler — this is the default), then casual (warm + brief), then witty (light/playful only if the relationship allows; otherwise a brief acknowledgement).
        """

        if let card {
            var block = "\n\nTHREAD CONTEXT (from prior conversations in this exact thread):"
            if !card.facts.isEmpty {
                block += "\nFacts:"
                for fact in card.facts { block += "\n  - \(fact)" }
            }
            if !card.openLoops.isEmpty {
                block += "\nOpen loops (still unresolved):"
                let f = DateFormatter()
                f.dateFormat = "yyyy-MM-dd"
                for loop in card.openLoops {
                    block += "\n  - \(loop.text) (added \(f.string(from: loop.addedDate)))"
                }
            }
            if !card.topics.isEmpty {
                block += "\nRecent topics: \(card.topics.joined(separator: ", "))"
            }
            if !card.notes.isEmpty {
                block += "\nNotes:\n\(card.notes)"
            }
            prompt += block
        }

        return prompt
    }

    func buildToolDefinitions() -> [[String: Any]] {
        #if REPLAI_EXTENSION
        return []
        #else
        return [
            [
                "name": "check_calendar",
                "description": "Check Google Calendar for events in a date range to determine the user's availability.",
                "input_schema": [
                    "type": "object",
                    "properties": [
                        "start_date": ["type": "string", "description": "ISO 8601 date e.g. 2026-04-20"],
                        "end_date": ["type": "string", "description": "ISO 8601 date e.g. 2026-04-22"]
                    ],
                    "required": ["start_date", "end_date"]
                ]
            ],
            [
                "name": "create_calendar_event",
                "description": "Create a Google Calendar event when the user is agreeing to a meeting.",
                "input_schema": [
                    "type": "object",
                    "properties": [
                        "title": ["type": "string"],
                        "start": ["type": "string", "description": "ISO 8601 datetime with timezone e.g. 2026-04-20T10:00:00-07:00"],
                        "end": ["type": "string", "description": "ISO 8601 datetime with timezone"],
                        "description": ["type": "string"]
                    ],
                    "required": ["title", "start", "end"]
                ]
            ],
            [
                "name": "web_search",
                "description": "Search the web for restaurants, businesses, facts, or anything requiring current information.",
                "input_schema": [
                    "type": "object",
                    "properties": [
                        "query": ["type": "string", "description": "Search query"]
                    ],
                    "required": ["query"]
                ]
            ],
            [
                "name": "search_gmail",
                "description": "Search the user's Gmail inbox for relevant prior emails. Use Gmail search operators for precision: from:domain.com, subject:keyword, has:attachment. For travel bookings use 'from:airfrance.com OR subject:\"booking confirmation\" OR subject:\"your itinerary\"'. For reservations use 'subject:reservation OR subject:confirmation'. Avoid generic natural-language queries — they match newsletters instead of transactional emails. For city searches, also try the IATA airport code (e.g. Chennai=MAA, Paris=CDG, Tokyo=NRT). If a multi-city itinerary is involved, search for each leg separately. For future trips, add after:2026/01/01 to avoid returning old bookings with the same destination.",
                "input_schema": [
                    "type": "object",
                    "properties": [
                        "query": ["type": "string", "description": "Gmail search query using operators. Examples: 'from:airfrance.com confirmation', 'subject:\"booking reference\" paris', 'from:united.com OR from:delta.com itinerary'"]
                    ],
                    "required": ["query"]
                ]
            ]
        ]
        #endif
    }

    private func apiKey() -> String {
        (UserDefaults(suiteName: appGroup)?.string(forKey: "claude_api_key") ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

enum ClaudeError: Error, Equatable, LocalizedError {
    case apiError(statusCode: Int)
    case parseError
    case missingApiKey

    var errorDescription: String? {
        switch self {
        case .apiError(let code): return "Anthropic API error (HTTP \(code))"
        case .parseError: return "Failed to parse Claude response"
        case .missingApiKey: return "API key not set — open ReplAI and add your key in Settings"
        }
    }
}
