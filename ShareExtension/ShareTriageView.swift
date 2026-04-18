import SwiftUI

struct ShareTriageView: View {
    let image: UIImage
    let onDismiss: () -> Void

    @State private var result: TriageResult?
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var progressStatus = ""
    @State private var isDismissed = false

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
                Text("Top reply copied to clipboard — return to your app and paste.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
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
        VStack(alignment: .leading, spacing: 8) {
            Text(draft.style.capitalized)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(draft.text)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Triage Logic

    private func runTriage() async {
        let ocr = OCRService()
        let claude = ClaudeService()
        let loader = SharedProfileLoader()

        var text: String
        do {
            let raw = try await ocr.extractText(from: image)
            // Strip non-ASCII to avoid emoji garbling OCR output
            text = raw.unicodeScalars
                .filter { $0.isASCII }
                .map { Character($0) }
                .reduce("") { $0 + String($1) }
        } catch {
            await MainActor.run {
                errorMessage = "Could not read the screenshot. Try again."
                isLoading = false
            }
            return
        }

        let profile = loader.loadProfile()
        let contact = loader.detectContact(from: text)

        do {
            let triageResult = try await claude.triage(
                conversationText: text,
                profile: profile,
                contact: contact
            )
            await MainActor.run {
                result = triageResult
                isLoading = false

                // Auto-copy top draft to clipboard
                if let topDraft = triageResult.drafts.first {
                    UIPasteboard.general.string = topDraft.text
                    let generator = UIImpactFeedbackGenerator(style: .medium)
                    generator.prepare()
                    generator.impactOccurred()
                }
            }

            // Auto-dismiss after 1.5s — user returns to original app and pastes
            try? await Task.sleep(for: .seconds(1.5))
            await MainActor.run {
                guard !isDismissed else { return }
                isDismissed = true
                onDismiss()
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
