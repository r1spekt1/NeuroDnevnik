# 06 — Build plan for tonight (demo 13:30)

Rule: after every milestone the app builds, runs and is committed. If a milestone runs > 30 min over, apply the cut list and move on.

| # | Time (approx.) | Milestone | Done when |
| --- | --- | --- | --- |
| M0 | 01:30–02:15 | Project, fonts, `Theme.swift`, SwiftData models, `DemoSeeder` (loads `demo_seed.json`, sets demoToday 2026-11-15 07:12) | app launches dark, seed rows exist (print counts) |
| M1 | 02:15–03:30 | **Home** 1:1 with `home.png`, navigation to placeholder Calendar/Insights/Report/Settings | screenshot matches PNG closely |
| M2 | 03:30–05:00 | **RuleBasedExtractor** + `MedicationDictionary` + XCTests on `test_utterances.json`; **QuickEntry** with text entry first, then `SpeechService` (hr-HR, partial results, waveform from audio level) | typing t01 gives the expected draft; speaking works in the simulator with the Mac mic |
| M3 | 05:00–06:00 | **Confirm** screen + edit sheets + save → Home list updates; "nisam prepoznao napad" state | full flow: Napad sada → speak → confirm → saved |
| M4 | 06:00–06:45 | **FoundationModelsExtractor** + `ExtractionService` (availability check, 8 s timeout, merge with rules) | on an eligible Mac/simulator FM is used; otherwise rules, no crash |
| M5 | 06:45–08:00 | **Calendar** (grid, colors, filters, month stats, day card) + **Attack detail** (read-only ok) | matches `kalendar.png`; new attack appears on today |
| M6 | 08:00–09:00 | **InsightsEngine** + unit tests against `expected_stats` + **Insights** view | 11 od 14, 6 od 14, 9 od 12, 6,8 → 5,8 computed |
| M7 | 09:00–10:15 | **Report**: preview, period chips, Swift Charts weekly bars, PDF via ImageRenderer, ShareLink, QR sheet | PDF opens in Files/Mail preview, one A4 page |
| M8 | 10:15–11:15 | Context live: Open-Meteo `WeatherService` (+ cache), HealthKit read (device only), Settings (demo toggle, load/clear data, extractor status) | pressure tile shows a live value when demo date is off |
| M9 | 11:15–12:00 | Polish: spacing vs PNGs, app icon, empty states, airplane-mode test, run on iPhone 14 (rules path) | checklist below passes |
| — | 12:00 | **Freeze.** Record a backup screen video of the full demo (simulator), push repo, prepare the download link | |
| — | 12:00–13:00 | Rehearse the demo script twice | |

## Cut list (cut from the top)

1. Onboarding pages (just request permissions on first use).
2. Notifications (duration follow-up, therapy reminder) — keep the „kasnije“ pill as UI only.
3. HealthKit live read (demo context stays).
4. Attack edit/delete (detail read-only).
5. QR sheet.
6. Live Open-Meteo (demo context stays).
7. Calendar filters and month swipe.
8. Foundation Models extractor (rules only — still say "AI na telefonu je spreman, na ovom uređaju radi rezervni sistem pravila").

Never cut: Home, Quick entry (text at minimum), Confirm, save, Calendar, Insights, Report PDF.

## Risks to check early

- **Foundation Models in the simulator:** needs macOS 26 on Apple silicon with Apple Intelligence on. Test in M4 with one prompt; if unavailable, skip to M5 (rules carry the demo).
- **Speech hr-HR on-device:** check `supportsOnDeviceRecognition`; if false, it needs internet — the demo in airplane mode then uses typed text.
- **iPhone 14:** no Foundation Models → rules path. Show FM on the simulator/Mac if it works there.
- **"Link za preuzimanje aplikacije":** the course gives 0 points if download links don't work. Decide tonight what the link is: TestFlight (needs a paid Apple Developer account; internal testers need no review) or a public GitHub repo + simulator build (`.app` zipped) + demo video. Prepare at least the GitHub repo + video by 12:00.

## Demo script (≈ 3 min)

1. Home: „Ovo je Anin dan: spavala je 5 h 10 min, pritisak pada, terapija u 08:00.“
2. Tap/hold **NAPAD SADA**, say: „Aura, cik-cak u lijevom oku od pola osam, uzela sam sumatriptan, noćas sam spavala pet sati.“ (Airplane mode on, if on-device speech works.)
3. Confirm: show the extracted fields; intensity „Nije rečeno“ → Dodaj → 6; save.
4. Calendar: today now colored; month stats.
5. Insights: „11 od 14 napada nakon noći kraće od 6 sati — statistika, ne AI.“
6. Report: 3 months → PDF → share sheet; QR.
7. Close with privacy: everything on the phone, only weather from the internet.

## Final checklist

- [ ] Cold start with demo data shows Home exactly like `home.png`
- [ ] t01 sentence (spoken and typed) → correct fields
- [ ] All 15 test utterances run in XCTest; type/start/medication accuracy reported in `NOTES.md`
- [ ] Insights numbers equal `expected_stats`
- [ ] PDF is one A4 page, Montenegrin diacritics render (č ć š ž đ)
- [ ] Works in airplane mode (except weather refresh)
- [ ] No crash when microphone/speech/HealthKit permission is denied
- [ ] Repo pushed, README with screenshots, backup demo video recorded
