import Foundation

actor ClaudeService {
    private let apiURL = URL(string: "https://api.anthropic.com/v1/messages")!
    private let model = "claude-haiku-4-5-20251001"
    private let appGroup = "group.com.PersonalAI.ReplAI"

    func triage(
        conversationText: String,
        profile: UserProfileDTO,
        contact: ContactDTO?
    ) async throws -> TriageResult {
        let systemPrompt = buildSystemPrompt(profile: profile, contact: contact)

        let key = apiKey()
        guard !key.isEmpty else { throw ClaudeError.missingApiKey }

        let body: [String: Any] = [
            "model": model,
            "max_tokens": 1024,
            "system": [
                [
                    "type": "text",
                    "text": systemPrompt,
                    "cache_control": ["type": "ephemeral"]
                ]
            ],
            "messages": [
                [
                    "role": "user",
                    "content": "Triage this message thread. Return ONLY valid JSON, no markdown, no preamble.\n\nTHREAD:\n\(conversationText)"
                ]
            ]
        ]

        var request = URLRequest(url: apiURL)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(key, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("prompt-caching-2024-07-31", forHTTPHeaderField: "anthropic-beta")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw ClaudeError.apiError(statusCode: code)
        }

        return try parseResponse(data)
    }

    // Internal — exposed for testing
    func buildSystemPrompt(profile: UserProfileDTO, contact: ContactDTO?) -> String {
        var prompt = """
        You are a messaging assistant for \(profile.name).

        USER PROFILE:
        - Default tone: \(profile.defaultTone.rawValue)
        - Casual sign-off: \(profile.casualSignOff)
        - Formal sign-off: \(profile.formalSignOff)
        - Never commit to: \(profile.neverCommitTo.isEmpty ? "nothing specified" : profile.neverCommitTo.joined(separator: ", "))
        - Additional context: \(profile.additionalContext.isEmpty ? "none" : profile.additionalContext)
        """

        if let contact {
            prompt += """

        CONTACT CONTEXT:
        - Name: \(contact.name)
        - Relationship: \(contact.relationship)
        - Preferred tone: \(contact.preferredTone.rawValue)
        - Notes: \(contact.notes.isEmpty ? "none" : contact.notes)
        """
        }

        prompt += """

        OUTPUT FORMAT — return ONLY this JSON structure, no markdown fences, nothing else:
        {
          "summary": "2 sentence max summary of what they want or are saying",
          "urgency": "high|medium|low",
          "drafts": [
            {"style": "casual", "text": "..."},
            {"style": "formal", "text": "..."},
            {"style": "brief", "text": "..."}
          ]
        }
        """

        return prompt
    }

    // Internal — exposed for testing
    func parseResponse(_ data: Data) throws -> TriageResult {
        struct APIResponse: Decodable {
            struct Content: Decodable { let text: String }
            let content: [Content]
        }
        struct TriageJSON: Decodable {
            let summary: String
            let urgency: String
            let drafts: [DraftJSON]
        }
        struct DraftJSON: Decodable {
            let style: String
            let text: String
        }

        let apiResponse: APIResponse
        do {
            apiResponse = try JSONDecoder().decode(APIResponse.self, from: data)
        } catch {
            throw ClaudeError.parseError
        }
        guard var text = apiResponse.content.first?.text else {
            throw ClaudeError.parseError
        }

        // Strip markdown fences if Claude wraps response despite instructions
        text = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let jsonData = text.data(using: .utf8) else {
            throw ClaudeError.parseError
        }

        let triage: TriageJSON
        do {
            triage = try JSONDecoder().decode(TriageJSON.self, from: jsonData)
        } catch {
            throw ClaudeError.parseError
        }

        return TriageResult(
            summary: triage.summary,
            urgency: UrgencyLevel(rawValue: triage.urgency) ?? .medium,
            drafts: triage.drafts.map { DraftReply(style: $0.style, text: $0.text) }
        )
    }

    private func apiKey() -> String {
        UserDefaults(suiteName: appGroup)?.string(forKey: "claude_api_key") ?? ""
    }
}

enum ClaudeError: Error, Equatable {
    case apiError(statusCode: Int)
    case parseError
    case missingApiKey
}
