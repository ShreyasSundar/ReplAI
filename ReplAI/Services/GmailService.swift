import Foundation
import PDFKit

struct GmailMessage {
    let subject: String
    let from: String
    let snippet: String
    let body: String
}

struct GmailService {
    private let baseURL = "https://gmail.googleapis.com/gmail/v1/users/me/messages"

    func searchMessages(query: String, maxResults: Int = 3) async throws -> [GmailMessage] {
        let token = try await freshToken()
        var components = URLComponents(string: baseURL)!
        components.queryItems = [
            .init(name: "q", value: query),
            .init(name: "maxResults", value: "\(maxResults)")
        ]
        var listRequest = URLRequest(url: components.url!)
        listRequest.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        print("[GmailService] Searching: \(components.url?.absoluteString ?? "")")
        let (listData, listResponse) = try await URLSession.shared.data(for: listRequest)
        print("[GmailService] Search HTTP \((listResponse as? HTTPURLResponse)?.statusCode ?? 0): \(String(data: listData, encoding: .utf8)?.prefix(500) ?? "(unreadable)")")
        let ids = try parseMessageIDs(from: listData)
        print("[GmailService] Found \(ids.count) message IDs")

        return try await withThrowingTaskGroup(of: GmailMessage?.self) { group in
            for id in ids.prefix(maxResults) {
                group.addTask { try? await self.fetchMessage(id: id, token: token) }
            }
            var messages: [GmailMessage] = []
            for try await msg in group {
                if let msg { messages.append(msg) }
            }
            return messages
        }
    }

    private func fetchMessage(id: String, token: String) async throws -> GmailMessage {
        var request = URLRequest(url: URL(string: "\(baseURL)/\(id)?format=full")!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            print("[GmailService] fetchMessage \(id) HTTP \(status): \(String(data: data, encoding: .utf8)?.prefix(200) ?? "")")
            throw URLError(.badServerResponse)
        }
        do {
            var msg = try parseMessage(from: data)
            let pdfText = try await fetchPDFAttachments(messageID: id, data: data, token: token)
            if !pdfText.isEmpty {
                msg = GmailMessage(subject: msg.subject, from: msg.from, snippet: msg.snippet,
                                   body: msg.body + "\n\n[Attachment]\n" + pdfText)
                print("[GmailService] fetched \(id): '\(msg.subject)' body=\(msg.body.count)chars (includes PDF)")
            } else {
                print("[GmailService] fetched \(id): '\(msg.subject)' body=\(msg.body.count)chars\n\(msg.body.prefix(400))")
            }
            return msg
        } catch {
            print("[GmailService] parseMessage \(id) failed: \(error)\nRaw: \(String(data: data, encoding: .utf8)?.prefix(300) ?? "")")
            throw error
        }
    }

    // MARK: - PDF Attachment Extraction

    private func fetchPDFAttachments(messageID: String, data: Data, token: String) async throws -> String {
        struct Body: Decodable { let data: String?; let attachmentId: String?; let size: Int? }
        struct PartItem: Decodable { let mimeType: String?; let filename: String?; let body: Body?; let parts: [PartItem]? }
        struct Payload: Decodable { let parts: [PartItem]? }
        struct Message: Decodable { let payload: Payload }

        guard let msg = try? JSONDecoder().decode(Message.self, from: data),
              let parts = msg.payload.parts else { return "" }

        func collectPDFParts(_ parts: [PartItem]) -> [PartItem] {
            var result: [PartItem] = []
            for part in parts {
                if part.mimeType == "application/pdf" || (part.filename?.lowercased().hasSuffix(".pdf") == true) {
                    result.append(part)
                }
                if let sub = part.parts { result += collectPDFParts(sub) }
            }
            return result
        }

        let pdfParts = collectPDFParts(parts)
        guard !pdfParts.isEmpty else { return "" }
        print("[GmailService] Found \(pdfParts.count) PDF attachment(s) in \(messageID)")

        var texts: [String] = []
        for part in pdfParts {
            guard let body = part.body else { continue }
            let pdfData: Data?

            if let inlineData = body.data {
                // Small attachment — data is inline (base64url encoded)
                let padded = inlineData.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
                let padLength = (4 - padded.count % 4) % 4
                pdfData = Data(base64Encoded: padded + String(repeating: "=", count: padLength))
            } else if let attachmentID = body.attachmentId {
                // Large attachment — fetch separately
                pdfData = try? await fetchAttachmentData(messageID: messageID, attachmentID: attachmentID, token: token)
            } else {
                pdfData = nil
            }

            if let pdfData, let text = extractPDFText(from: pdfData), !text.isEmpty {
                let filename = part.filename ?? "attachment.pdf"
                print("[GmailService] Extracted \(text.count) chars from PDF '\(filename)'")
                texts.append("[\(filename)]\n\(text)")
            }
        }
        return texts.joined(separator: "\n\n")
    }

    private func fetchAttachmentData(messageID: String, attachmentID: String, token: String) async throws -> Data {
        let url = URL(string: "\(baseURL)/\(messageID)/attachments/\(attachmentID)")!
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, _) = try await URLSession.shared.data(for: request)
        struct AttachmentResponse: Decodable { let data: String }
        let response = try JSONDecoder().decode(AttachmentResponse.self, from: data)
        let padded = response.data.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        let padLength = (4 - padded.count % 4) % 4
        guard let decoded = Data(base64Encoded: padded + String(repeating: "=", count: padLength)) else {
            throw URLError(.cannotDecodeContentData)
        }
        return decoded
    }

    private func extractPDFText(from data: Data) -> String? {
        guard let pdf = PDFDocument(data: data) else { return nil }
        let text = (0..<pdf.pageCount)
            .compactMap { pdf.page(at: $0)?.string }
            .joined(separator: "\n")
        return text.isEmpty ? nil : text
    }

    // MARK: - Parsing

    func parseMessageIDs(from data: Data) throws -> [String] {
        struct Response: Decodable {
            struct Message: Decodable { let id: String }
            let messages: [Message]?
        }
        return (try JSONDecoder().decode(Response.self, from: data)).messages?.map(\.id) ?? []
    }

    func parseMessage(from data: Data) throws -> GmailMessage {
        struct Header: Decodable { let name: String; let value: String }
        struct Body: Decodable { let data: String? }
        struct Payload: Decodable { let headers: [Header]; let body: Body?; let parts: [PartItem]?; let mimeType: String? }
        struct PartItem: Decodable { let mimeType: String?; let body: Body?; let parts: [PartItem]? }
        struct Message: Decodable { let snippet: String; let payload: Payload }

        let msg = try JSONDecoder().decode(Message.self, from: data)
        let headers = msg.payload.headers
        let subject = headers.first(where: { $0.name == "Subject" })?.value ?? "(No subject)"
        let from = headers.first(where: { $0.name == "From" })?.value ?? ""

        func decodeBase64(_ string: String) -> String? {
            let padded = string.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
            let padLength = (4 - padded.count % 4) % 4
            return Data(base64Encoded: padded + String(repeating: "=", count: padLength))
                .flatMap { String(data: $0, encoding: .utf8) }
        }

        func extractHtml(from parts: [PartItem]) -> String? {
            for part in parts {
                if part.mimeType == "text/html", let d = part.body?.data, let t = decodeBase64(d), !t.isEmpty { return t }
                if let sub = part.parts, let t = extractHtml(from: sub) { return t }
            }
            return nil
        }
        func extractAny(from parts: [PartItem]) -> String? {
            for part in parts {
                if let d = part.body?.data, let t = decodeBase64(d), !t.isEmpty { return t }
                if let sub = part.parts, let t = extractAny(from: sub) { return t }
            }
            return nil
        }

        var body = msg.snippet
        if let d = msg.payload.body?.data, let t = decodeBase64(d), !t.isEmpty {
            body = t
        } else if let parts = msg.payload.parts {
            body = extractHtml(from: parts) ?? extractAny(from: parts) ?? msg.snippet
        }

        let cleanedBody: String
        if body.contains("<") && body.contains(">") {
            var stripped = body
            stripped = stripped.replacingOccurrences(of: "<style[^>]*>[\\s\\S]*?</style>", with: " ", options: .regularExpression)
            stripped = stripped.replacingOccurrences(of: "<script[^>]*>[\\s\\S]*?</script>", with: " ", options: .regularExpression)
            stripped = stripped.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
            let joined = stripped
                .components(separatedBy: .whitespacesAndNewlines)
                .filter { !$0.isEmpty }
                .joined(separator: " ")
            cleanedBody = joined
                .replacingOccurrences(of: "&amp;", with: "&")
                .replacingOccurrences(of: "&lt;", with: "<")
                .replacingOccurrences(of: "&gt;", with: ">")
                .replacingOccurrences(of: "&quot;", with: "\"")
                .replacingOccurrences(of: "&#39;", with: "'")
                .replacingOccurrences(of: "&nbsp;", with: " ")
                .replacingOccurrences(of: "&#[0-9]+;", with: "", options: .regularExpression)
        } else {
            cleanedBody = body
        }
        return GmailMessage(subject: subject, from: from, snippet: msg.snippet, body: cleanedBody)
    }

    // Always refresh before use — access tokens expire after 1 hour
    private func freshToken() async throws -> String {
        try await GoogleAuthService.shared.refreshAccessToken()
        return try await GoogleAuthService.shared.validAccessToken()
    }

    func formatForContext(_ messages: [GmailMessage]) -> String {
        guard !messages.isEmpty else { return "No relevant emails found." }
        return messages.enumerated().map { i, msg in
            "Email \(i+1) — From: \(msg.from), Subject: \(msg.subject)\n\(msg.body.prefix(8000))"
        }.joined(separator: "\n\n")
    }
}
