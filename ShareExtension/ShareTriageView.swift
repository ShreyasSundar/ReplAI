import SwiftUI

struct ShareTriageView: View {
    let image: UIImage
    let onDismiss: () -> Void

    @State private var result: TriageResult?
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var progressStatus = ""
    @State private var isDismissed = false
    @State private var copiedDraftID: UUID?

    var body: some View {
        VStack(spacing: 0) {
            dragHandle
            if isLoading {
                loadingView
            } else if let errorMessage {
                errorView(errorMessage)
            } else if let result {
                resultView(result)
            }
        }
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .shadow(radius: 20)
        .padding(.horizontal, 8)
        .padding(.bottom, 8)
        .task { await runTriage() }
    }

    // MARK: - Subviews

    private var dragHandle: some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(Color.secondary.opacity(0.3))
            .frame(width: 40, height: 5)
            .padding(.top, 12)
            .padding(.bottom, 4)
    }

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
            Text(progressStatus.isEmpty ? "Reading thread…" : progressStatus)
                .foregroundStyle(.secondary)
                .animation(.easeInOut, value: progressStatus)
        }
        .frame(maxWidth: .infinity)
        .padding(40)
    }

    private func errorView(_ message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.largeTitle)
                .foregroundStyle(.orange)
            Text(message)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            HStack(spacing: 12) {
                Button("Retry") {
                    errorMessage = nil
                    isLoading = true
                    Task { await runTriage() }
                }
                .buttonStyle(.borderedProminent)
                Button("Dismiss") {
                    guard !isDismissed else { return }
                    isDismissed = true
                    onDismiss()
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(24)
    }

    private func resultView(_ result: TriageResult) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                summaryCard(result.summary)
                urgencyRow(result.urgency)
                draftsSection(result.drafts)
                Button("Dismiss") {
                    guard !isDismissed else { return }
                    isDismissed = true
                    onDismiss()
                }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 8)
            }
            .padding()
        }
    }

    private func summaryCard(_ summary: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Summary", systemImage: "text.quote")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(summary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func urgencyRow(_ urgency: UrgencyLevel) -> some View {
        HStack {
            Text("Urgency:")
                .font(.caption)
                .foregroundStyle(.secondary)
            urgencyBadge(urgency)
        }
    }

    private func urgencyBadge(_ urgency: UrgencyLevel) -> some View {
        let color: Color = urgency == .high ? .red : urgency == .medium ? .orange : .green
        return Text(urgency.rawValue.capitalized)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color)
            .clipShape(Capsule())
    }

    private func draftsSection(_ drafts: [DraftReply]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Suggested Replies")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            ForEach(Array(drafts.enumerated()), id: \.offset) { _, draft in
                draftCard(draft)
            }
        }
    }

    private func draftCard(_ draft: DraftReply) -> some View {
        let isCopied = copiedDraftID == draft.id
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(draft.style.capitalized)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    let defaults = UserDefaults(suiteName: "group.com.PersonalAI.ReplAI")
                    defaults?.set(draft.text, forKey: "pending_draft_copy")
                    defaults?.synchronize()
                    let generator = UIImpactFeedbackGenerator(style: .medium)
                    generator.prepare()
                    generator.impactOccurred()
                    copiedDraftID = draft.id
                    Task {
                        try? await Task.sleep(for: .seconds(2))
                        if copiedDraftID == draft.id { copiedDraftID = nil }
                    }
                } label: {
                    Label(isCopied ? "Saved" : "Copy", systemImage: isCopied ? "checkmark" : "doc.on.doc")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(isCopied ? .green : .accentColor)
                }
                .buttonStyle(.borderless)
            }
            Text(draft.text)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isCopied ? Color.green.opacity(0.5) : Color.clear, lineWidth: 1.5)
        )
    }

    // MARK: - Triage Logic

    private func runTriage() async {
        EphemeralStore().clear()
        let ocr = OCRService()
        let claude = ClaudeService()
        let loader = SharedProfileLoader()

        let cleanMessages: [ConversationMessage]
        let header: String?
        do {
            async let messagesAsync = ocr.extractMessages(from: image)
            async let headerAsync = ocr.extractThreadHeader(from: image)
            let rawMessages = try await messagesAsync
            header = try await headerAsync
            cleanMessages = rawMessages.map {
                ConversationMessage(
                    text: $0.text.unicodeScalars.filter { $0.isASCII }.map { Character($0) }.reduce("") { $0 + String($1) },
                    sender: $0.sender
                )
            }
        } catch {
            await MainActor.run {
                errorMessage = "Could not read the screenshot. Try again."
                isLoading = false
            }
            return
        }

        guard !cleanMessages.isEmpty else {
            await MainActor.run {
                errorMessage = "No text found in the screenshot."
                isLoading = false
            }
            return
        }

        let profile = loader.loadProfile()
        let joined = cleanMessages.map(\.text).joined(separator: "\n")
        let contact = loader.detectContact(from: joined)

        let threadID = header ?? contact?.name ?? "Unknown"
        let participants = contact.map { [$0.name] } ?? (header.map { [$0] } ?? [])
        let kind: ThreadKind = ContextCardUpdater.inferThreadKind(from: cleanMessages, participantHint: participants.count)
        let card = loader.loadThreadCard(threadID: threadID, kind: kind)

        await claude.setProgressCallback { [self] status in
            Task { @MainActor in progressStatus = status }
        }

        do {
            let triageResult = try await claude.triage(
                messages: cleanMessages,
                profile: profile,
                contact: contact,
                existingTopics: card?.topics ?? [],
                card: card
            )
            EphemeralStore().save(triageResult)

            let pending = PendingThreadCardUpdate(
                threadID: threadID,
                threadKind: kind,
                displayTitle: header ?? threadID,
                participants: participants,
                topicsToMerge: triageResult.topics,
                contextUpdate: triageResult.contextUpdate
            )
            if let pendingData = try? JSONEncoder().encode(pending) {
                UserDefaults(suiteName: "group.com.PersonalAI.ReplAI")?
                    .set(pendingData, forKey: "pending_thread_card_update")
            }

            if let topDraft = triageResult.drafts.first?.text, !topDraft.isEmpty {
                let defaults = UserDefaults(suiteName: "group.com.PersonalAI.ReplAI")
                defaults?.set(topDraft, forKey: "pending_draft_copy")
                defaults?.synchronize()
            }
            await MainActor.run {
                result = triageResult
                isLoading = false
            }

        } catch ClaudeError.missingApiKey {
            await MainActor.run {
                errorMessage = "API key not set. Open ReplAI and add your key in Settings."
                isLoading = false
            }
        } catch {
            await MainActor.run {
                errorMessage = "Something went wrong. Please try again."
                isLoading = false
            }
        }
    }
}
