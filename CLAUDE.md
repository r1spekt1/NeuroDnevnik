# CLAUDE.md — Neuro Dnevnik (iOS MVP)

You are building **Neuro Dnevnik**, a native iOS app (SwiftUI) for people with migraine (and later epilepsy). The user dictates what happened during an attack; the app turns that free speech into a structured record **on the device**, joins it with sleep, heart rate and weather, shows simple insights, and exports a one-page PDF for the neurologist.

This is a university project (course FIST3ST Savremene tehnologije). The **demo is tomorrow at 13:30**. Work in small, always-runnable steps. A working demo beats a complete feature list.

Read these before writing code, in this order:

1. `docs/06-build-plan.md` — the night's plan, milestones, what to cut first. **Follow it.**
2. `docs/01-product.md` — what the app is, scope, requirements.
3. `docs/03-architecture.md` — modules, frameworks, data flow, fallbacks.
4. `docs/02-data.md` — models, extraction schema, demo data.
5. `docs/05-design.md` + `design/mockups.html` + `design/screens/*.png` — the UI, 1:1.
6. `docs/04-insights.md` — how insights are computed.

## Non-negotiables

- **Platform:** iOS 26+, Swift 6, SwiftUI, SwiftData. Xcode 26. No third-party dependencies unless the plan says so (none are needed).
- **Everything on device.** No backend, no accounts, no analytics. The only network call is Open-Meteo (weather), with the location rounded to 2 decimals. Health data never leaves the phone except the PDF the user shares.
  - **Exception (user decision, 2026-12-12):** opt-in cloud extraction with Claude (`ClaudeExtractor`). Off by default, unless the build carries a key from `Config/Secrets.xcconfig` (git-ignored; used for the TestFlight build): then it is on, and the user can turn it off in Settings › Oblak or paste their own key (Keychain wins). Used only when Foundation Models is unavailable; sends only the transcript text. Without it the app still works fully offline.
- **AI on device with a fallback.** Extraction uses Apple Foundation Models (`LanguageModelSession` + `@Generable`) when `SystemLanguageModel.default.availability == .available`, and **always** falls back to the deterministic `RuleBasedExtractor` otherwise (device not eligible — e.g. iPhone 14 —, Apple Intelligence off, model not ready, unsupported language, error, or timeout > 8 s). The demo must work with the fallback alone.
- **The model never guesses.** Fields not said stay `nil`; the UI shows "Nije rečeno" with an "Dodaj" button, or schedules a follow-up question (duration).
- **No diagnosis.** Insights are observations with numbers, always with "Zapažanja iz dnevnika, nisu dijagnoza."
- **UI language: Montenegrin (Latin script, ijekavian).** All user-facing strings in Montenegrin, exactly as in the mockups. Code, identifiers and comments in English. Put strings in a `Localizable.xcstrings` (source language `sr-Latn-ME`), or a `L10n` enum if time is short.
- **Design is fixed.** Match `design/screens/*.png`: dark graphite background, Anton for display text (uppercase), Archivo for everything else, the Pharma palette. Tokens are in `docs/05-design.md` and `design/Theme.swift`. Do not invent new colors.
- **Demo data:** `data/demo_seed.json` is loaded on first launch (and via Settings › "Učitaj demo podatke"). The numbers on Insights and Report must come out of real computation on that data, not hard-coded text.

## How to work

- Create the Xcode project as `NeuroDnevnik` (bundle id `me.pavle.neurodnevnik` unless told otherwise), iPhone only, portrait, dark appearance forced (`.preferredColorScheme(.dark)`).
- Follow the folder structure in `docs/03-architecture.md`.
- After each milestone: build, run in the simulator, compare the screen with its PNG, commit (`git commit -m "M3: confirm screen"`).
- Keep services behind protocols (`Extractor`, `SpeechService`, `ContextProvider`, `WeatherService`) so mocks/fallbacks swap in without touching views.
- Write XCTests for the extractors using `data/test_utterances.json` (field-level accuracy, at least for type, start, medications). Do not block the night on test coverage beyond that.
- When something Apple-specific doesn't work in the simulator (HealthKit data, microphone, Foundation Models on an ineligible Mac), keep going with the fallback/mock and note it in `NOTES.md`. Never stop the build for it.
- If you must cut scope, cut in the order listed in `docs/06-build-plan.md` › "Cut list". Never cut: quick entry → confirm → save → calendar → insights → PDF.

## Definition of done (for the demo)

1. Launch shows Home with demo data (Ana, Nov 15).
2. "Napad sada" → speak (or type) the sample sentence → the "Provjeri zapis" screen shows extracted fields → save.
3. Calendar shows the new attack on today's date in the right intensity color.
4. Insights show the sleep, pressure, medication and intensity cards computed from data (11 od 14 … etc. on seed data).
5. Report screen renders the PDF preview and shares it via the share sheet; QR shows a summary.
6. Works in airplane mode, except fetching fresh weather.
