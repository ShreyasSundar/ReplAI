# ReplAI

Screenshot a message thread on iPhone, get three reply drafts that *actually* know what you've been doing — not just what's in the screenshot.

ReplAI is an iOS app that turns a Back Tap (or Shortcut) into a one-step triage flow: it OCRs your message screenshot, hands the conversation to Claude Sonnet 4.6 with a rich agentic toolbox, and surfaces three ready-to-send drafts that you can paste or insert via a custom keyboard. The drafts know about your calendar, your inbox, and the wider web — not because you typed any of it, but because Claude can reach out and check while it's drafting.

## What makes ReplAI different: live context from Gmail and Google Calendar

Most "AI reply" apps draft from the screenshot alone. ReplAI runs Claude as an **agentic loop with first-class connectors** to the two surfaces that hold most of the missing context for a real reply:

### 📅 Google Calendar connector
Claude can call into your real calendar to check availability before committing you to anything. When your friend asks *"free Friday at 3?"*, ReplAI doesn't guess — it queries `list_calendar_events` against your primary calendar, sees the standing 3:00 PM call you forgot about, and drafts a reply that proposes 4:30 instead. It can also `create_calendar_event` when a draft commits you to something, so the calendar stays in sync with what you actually said yes to.

Implementation: `ReplAI/Services/CalendarService.swift` — Google Calendar API v3, OAuth-scoped, multi-calendar event aggregation with timezone-aware display formatting.

### 📧 Gmail connector
Many message threads reference an email earlier in the day ("about the deck I sent" / "did you see the contract from legal?"). Claude can call `search_gmail_threads` to find the relevant message and pull the body via `get_gmail_message`, then draft a reply that actually addresses the substance — not a vague "yeah I'll take a look."

Implementation: `ReplAI/Services/GmailService.swift` — Gmail API v1 search + fetch, with thread-level scoping and inline-body extraction.

### 🌐 Brave Search connector (bonus)
For the long tail — public events, news, names — `web_search` keeps Claude grounded in the real world rather than its 2024-era training cutoff.

Implementation: `ReplAI/Services/WebSearchService.swift`.

These three connectors are why the drafts feel like they came from a thoughtful version of *you* rather than a generic auto-responder. Claude orchestrates them through a tool-use loop in `ReplAI/Services/ClaudeService.swift` (`claude-sonnet-4-6`).

## Thread-scoped memory (Thread Context Cards)

ReplAI maintains a per-thread **context card** — Facts, Open Loops, Topics, free-form Notes — that compounds across every triage. Compartmentalization is strict: facts learned in your 1:1 with Alice **never** leak into the Friday Crew group chat, even when Alice is in both. Thread identity comes from OCR'ing the iMessage title bar; the composite `(threadID, threadKind)` key gates every read and write.

After each triage, Claude returns a structured delta (`facts_to_add`, `open_loops_to_close`, `notes_append`, …) that the app applies atomically. Manual edits in the Threads tab are mirrored back to the App Group so the Share Extension sees them on the next triage.

## Architecture at a glance

```
┌────────────────────┐         ┌─────────────────────────┐
│  Back Tap Shortcut │────────▶│  TriageMessageIntent     │
│  (or Share Sheet)  │         │  (App Intents)           │
└────────────────────┘         └────────────┬─────────────┘
                                             │
                              ┌──────────────┴────────────────┐
                              │                                │
                       ┌──────▼──────┐                  ┌──────▼──────┐
                       │  OCRService │                  │ ClaudeService│
                       │  (Vision)   │                  │  (Sonnet 4.6)│
                       │  - messages │                  │  agentic loop│
                       │  - title bar│                  └──────┬──────┘
                       └─────────────┘                         │
                                                        ┌──────┴──────┐
                                                        │             │
                                                 ┌──────▼──┐    ┌────▼────┐
                                                 │ Calendar│    │  Gmail  │
                                                 │ (Google)│    │ (Google)│
                                                 └─────────┘    └─────────┘
                                                        │
                                                  ┌─────▼──────┐
                                                  │ Brave Web  │
                                                  │   Search   │
                                                  └────────────┘
                                                        │
                              ┌─────────────────────────┴────────┐
                              │  TriageResult {summary, urgency, │
                              │  drafts[3], context_update}      │
                              └─────────────────┬────────────────┘
                                                │
                ┌───────────────────────────────┼─────────────────────────┐
                │                                │                         │
        ┌───────▼────────┐             ┌─────────▼────────┐       ┌────────▼────────┐
        │ EphemeralStore │             │ ThreadContextCard│       │ KeyboardExtension│
        │  (24h, App Grp)│             │  (SwiftData)     │       │  draft picker    │
        └────────────────┘             └──────────────────┘       └─────────────────┘
                │
        ┌───────▼────────┐
        │  Latest tab    │
        │  (3 drafts +   │
        │   context hint)│
        └────────────────┘
```

**Three targets:**
- `ReplAI` — main app, SwiftData, all services
- `ShareExtension` — receives screenshots from the share sheet; runs OCR + triage; relays draft + pending card update to the main app via App Group
- `KeyboardExtension` — custom keyboard that surfaces the latest three drafts as one-tap chips

## Tech stack

Swift • SwiftUI • SwiftData (iOS 17+) • Vision (OCR + bounding-box sender classification) • AppIntents (Back Tap / Shortcuts) • ASWebAuthenticationSession + PKCE (Google OAuth) • Keychain (token storage) • XCTest • Xcode 16+

## Project layout

```
ReplAI/
├── Models/
│   ├── ThreadContextCard.swift        # SwiftData @Model — per-thread memory
│   ├── ThreadContextCardDTO.swift     # ThreadKind, OpenLoop, App Group mirror
│   ├── TriageResult.swift             # Claude's response shape + ContextUpdate deltas
│   ├── ConversationMessage.swift      # OCR'd message with sender classification
│   ├── UserProfile.swift / DTO        # User tone, sign-offs, never-commit list
│   └── Contact.swift / DTO            # Per-person tone preferences
├── Services/
│   ├── ClaudeService.swift            # Sonnet 4.6 agentic tool-use loop
│   ├── OCRService.swift               # Vision text recognition + title-bar detection
│   ├── ContextCardUpdater.swift       # Pure delta application + thread detection
│   ├── ContextCardMigrator.swift      # One-shot ContactTopics → ThreadContextCard
│   ├── CalendarService.swift          # ⭐ Google Calendar API v3
│   ├── GmailService.swift             # ⭐ Gmail API v1
│   ├── WebSearchService.swift         # Brave Search API
│   ├── GoogleAuthService.swift        # PKCE OAuth flow
│   ├── KeychainService.swift          # Token persistence
│   ├── ProfileService.swift           # SwiftData ↔ App Group mirror
│   └── EphemeralStore.swift           # 24h latest-triage cache
├── Views/
│   ├── LatestTriageView.swift         # Three drafts + context indicator
│   ├── ThreadsListView.swift          # Searchable corpus of thread cards
│   ├── ThreadDetailView.swift         # Editable Facts/Loops/Topics/Notes
│   ├── ContactsView.swift             # (under Settings → People)
│   ├── ProfileSetupView.swift         # First-run onboarding
│   └── SettingsView.swift             # Google sign-in, Brave key, keyboard setup
├── Intents/
│   └── TriageMessageIntent.swift      # App Intent entry point for Shortcuts
├── ContentView.swift                  # Tab bar: Latest | Threads | Settings
└── ReplAIApp.swift                    # @main, model container, migration trigger

ShareExtension/
├── ShareViewController.swift
├── ShareTriageView.swift              # Mirrors TriageMessageIntent for share sheet
└── SharedProfileLoader.swift          # Reads App Group state

KeyboardExtension/
├── KeyboardViewController.swift
└── DraftToolbarView.swift             # Draft picker UI

ReplAITests/                           # 99 tests, all green
```

## Setup

> ReplAI talks to live Anthropic, Google, and Brave APIs. You'll need accounts and credentials for each. Personal-use only — there's no shared backend.

### 1. Clone and open

```bash
git clone https://github.com/<you>/ReplAI.git
cd ReplAI
open ReplAI.xcodeproj
```

### 2. Anthropic API key

Get a key from [console.anthropic.com](https://console.anthropic.com/), then in the app: **Settings → Anthropic API key** and paste. Stored in Keychain.

### 3. Google Cloud project (for Calendar + Gmail)

1. Create a project at [console.cloud.google.com](https://console.cloud.google.com/).
2. Enable **Google Calendar API** and **Gmail API**.
3. Configure the OAuth consent screen (External, test users include your own email).
4. Create an **iOS OAuth 2.0 client ID**. Bundle identifier: `com.PersonalAI.ReplAI` (or change in Xcode + Info.plist).
5. Replace the client ID in two places in this repo:
   - `ReplAI/Services/GoogleAuthService.swift` — the `clientID` constant
   - `ReplAI/Info.plist` — the two `CFBundleURLSchemes` entries (reverse-DNS form: `com.googleusercontent.apps.<your-client-id>`)
6. Add the matching scopes: `https://www.googleapis.com/auth/calendar.readonly`, `https://www.googleapis.com/auth/calendar.events`, `https://www.googleapis.com/auth/gmail.readonly`.
7. In the app: **Settings → Connect Google** and complete the OAuth flow.

### 4. Brave Search API key (optional, enables web_search tool)

Get a key at [api.search.brave.com](https://api.search.brave.com/) (free tier is enough). In the app: **Settings → Brave Search key**.

### 5. Build and run

⌘R on an iPhone 17 Pro simulator works for everything *except* the keyboard extension and Back Tap (both need a physical device).

### 6. Wire the Back Tap shortcut

On device: **Settings → Accessibility → Touch → Back Tap → Double Tap → Run Shortcut → "Triage Message"** (the Shortcut you build around the `TriageMessageIntent`).

## Tests

```bash
xcodebuild test \
  -project ReplAI.xcodeproj \
  -scheme ReplAI \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

99 tests, covering OCR sender classification, delta application, header selection, App Group mirroring, ContactTopics→ThreadContextCard migration, system-prompt construction, and Codable round-trips for every shipped payload.

## License

Personal project — no license granted. You're welcome to read it; ping me if you want to fork.

## Status

Personal pet project, day-driven. Phase 2 (agentic services) and Phase 3 (thread cards) are merged. Awaiting on-device validation of the full triage→card→keyboard loop.
