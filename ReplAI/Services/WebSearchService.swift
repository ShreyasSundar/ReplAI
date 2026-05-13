import Foundation

struct SearchResult {
    let title: String
    let url: String
    let description: String
}

struct WebSearchService {
    private let baseURL = "https://api.search.brave.com/res/v1/web/search"
    private let appGroup = "group.com.PersonalAI.ReplAI"

    func search(query: String, count: Int = 5) async throws -> [SearchResult] {
        guard let apiKey = UserDefaults(suiteName: appGroup)?.string(forKey: "brave_api_key"),
              !apiKey.isEmpty else {
            throw WebSearchError.missingAPIKey
        }

        var components = URLComponents(string: baseURL)!
        components.queryItems = [
            .init(name: "q", value: query),
            .init(name: "count", value: "\(count)")
        ]
        var request = URLRequest(url: components.url!)
        request.setValue(apiKey, forHTTPHeaderField: "X-Subscription-Token")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, _) = try await URLSession.shared.data(for: request)
        return try parseResults(from: data)
    }

    func parseResults(from data: Data) throws -> [SearchResult] {
        struct Result: Decodable { let title: String; let url: String; let description: String }
        struct WebResults: Decodable { let results: [Result] }
        struct Response: Decodable { let web: WebResults? }

        let response = try JSONDecoder().decode(Response.self, from: data)
        return (response.web?.results ?? []).map {
            SearchResult(title: $0.title, url: $0.url, description: $0.description)
        }
    }

    func formatForContext(_ results: [SearchResult], query: String) -> String {
        guard !results.isEmpty else { return "No search results found for: \(query)" }
        let lines = results.enumerated().map { i, r in "\(i+1). \(r.title)\n   \(r.description)" }
        return "Web search results for \"\(query)\":\n" + lines.joined(separator: "\n\n")
    }
}

enum WebSearchError: Error {
    case missingAPIKey
}
