# 03 — Architecture

## Principle

Everything runs on the phone. No server in the MVP. From outside come only weather data (Open-Meteo) and, in the future, a new model with an app update. The only way health data leaves is the PDF the user shares.

```
            ┌──────────────────────── iPhone ─────────────────────────┐
 voice ───► │ SpeechService ─► transcript ─► ExtractionService        │
 text  ───► │                                 ├ FoundationModelsExtractor (if available)
            │                                 └ RuleBasedExtractor (always as fallback)
            │                                        │ AttackDraft
            │                              ConfirmView (user edits) │
            │                                        ▼               │
            │  HealthKit ─► ContextService ─► SwiftData store ◄─ WeatherService ◄── Open-Meteo (HTTPS)
            │                                        │               │
            │                     InsightsEngine ◄───┤               │
            │                     ReportService ─────┴─► PDF ─► ShareLink ──► neurologist
            └──────────────────────────────────────────────────────────┘
   (offline, not in app) HPC: fine-tuning + quantization of a model for the Android/llama.cpp version
```

## Frameworks

| Need | Framework | Notes |
| --- | --- | --- |
| UI | SwiftUI, NavigationStack, sheets | dark only, custom tab bar not needed: Home is the hub (see design) |
| Storage | SwiftData | file protection `.complete` |
| Speech → text | Speech (`SFSpeechRecognizer(locale: hr-HR)`, `SFSpeechAudioBufferRecognitionRequest`), AVFoundation (`AVAudioEngine`) | set `requiresOnDeviceRecognition = true` when `supportsOnDeviceRecognition`; otherwise allow server and show the "Bez interneta" chip only when on-device. Partial results → live transcript. Croatian `hr-HR` is in the supported list; there is no Serbian locale. |
| Extraction | FoundationModels (`SystemLanguageModel`, `LanguageModelSession`, `@Generable`) | Requires iOS 26, Apple Intelligence device (iPhone 15 Pro or newer; **not iPhone 14**), Apple Intelligence on, supported language. Simulator: works on an Apple silicon Mac with macOS 26 and Apple Intelligence enabled — verify early (M2). Fallback otherwise. |
| Context | HealthKit (`.sleepAnalysis`, `.restingHeartRate`, `.stepCount`) | read-only. In the simulator there is no data: use demo data (`source = "demo"`). |
| Weather | URLSession + Codable | Open-Meteo, see 02-data.md |
| Location | CoreLocation, `requestWhenInUseAuthorization`, reduced accuracy is fine | fallback Podgorica 42.44, 19.26 |
| PDF | `ImageRenderer` → `CGContext` PDF (A4 595×842 pt) | one page |
| QR | CoreImage `CIFilter.qrCodeGenerator()` | encodes a short text summary, not the PDF |
| Notifications | UserNotifications | duration follow-up (4 h), therapy reminder 08:00 |
| Charts | Swift Charts | weekly bars on the report; bars in insights can be plain shapes |

## Info.plist keys (Montenegrin texts)

- `NSMicrophoneUsageDescription`: „Mikrofon koristimo samo dok držiš dugme, da zabilježimo napad.“
- `NSSpeechRecognitionUsageDescription`: „Govor pretvaramo u tekst na telefonu, da ne moraš kucati tokom napada.“
- `NSHealthShareUsageDescription`: „San, puls i koraci pomažu da pronađemo okidače napada. Podaci ostaju na telefonu.“
- `NSLocationWhenInUseUsageDescription`: „Približna lokacija služi samo za vremensku prognozu (pritisak).“
- HealthKit capability on, Background Modes not needed.

## Project structure

```
NeuroDnevnik/
  App/            NeuroDnevnikApp.swift, AppState.swift (demoToday, onboarding flag)
  Design/         Theme.swift (colors, fonts), Components/ (Chip, Tile, CTAButton, WhiteCard, FieldRow, Avatar, StatusPill)
  Models/         Attack.swift, MedicationIntake.swift, DailyContext.swift, TherapyPlan.swift, AttackType+UI.swift
  Services/
    Speech/       SpeechService.swift (protocol + Apple implementation + MockSpeechService)
    Extraction/   Extractor.swift (protocol), FoundationModelsExtractor.swift, RuleBasedExtractor.swift, MedicationDictionary.swift, ExtractionService.swift (chooses + timeout + fallback)
    Context/      HealthService.swift, WeatherService.swift, ContextService.swift (fills DailyContext)
    Insights/     InsightsEngine.swift
    Report/       ReportService.swift (PDF + QR)
    Demo/         DemoSeeder.swift (loads demo_seed.json)
  Features/
    Home/         HomeView.swift
    QuickEntry/   QuickEntryView.swift, QuickEntryViewModel.swift
    Confirm/      ConfirmView.swift, FieldEditSheets.swift
    Calendar/     CalendarView.swift
    Insights/     InsightsView.swift
    Report/       ReportView.swift, ReportPDFView.swift
    Detail/       AttackDetailView.swift (should)
    Settings/     SettingsView.swift (should)
    Onboarding/   OnboardingView.swift (should)
  Resources/      Fonts (Anton-Regular, Archivo-Regular/SemiBold/Bold), demo_seed.json, medications_me.json, Localizable.xcstrings
NeuroDnevnikTests/ ExtractorTests.swift (uses test_utterances.json), InsightsEngineTests.swift (uses expected_stats)
```

## ExtractionService logic

```swift
func extract(_ text: String, now: Date) async -> (AttackDraft?, source: String) {
    let rules = RuleBasedExtractor().extract(text, now: now)          // always, instant
    guard FoundationModelsExtractor.isAvailable else { return (rules, "rules") }
    do {
        let fm = try await withTimeout(seconds: 8) { try await FoundationModelsExtractor().extract(text, now: now) }
        return (merge(primary: fm, fallback: rules), "foundation-models")  // fill FM nils from rules where rules are confident (meds from dictionary, explicit numbers)
    } catch { return (rules, "rules") }
}
```

Show the source subtly on the confirm screen in debug builds ("AI na telefonu" vs "pravila"), useful for the demo explanation.

## Navigation

Home is the hub (no tab bar in the design):
- Home → "Napad sada" (full-screen cover, QuickEntry) → Confirm (push inside the cover) → save → dismiss to Home with a toast „Zapis sačuvan“.
- Home → chips row: "Danas" (Home), "Sedmica"/"Mjesec" → Calendar, "Terapija" → Therapy sheet (should). Alternatively add buttons; keep chips as in the mockup.
- Home → avatar → Settings. Home → "Posljednji zapisi · Sve" → Calendar. List item → Attack detail.
- Home toolbar or a row of 3 small icon buttons under the last records (Kalendar, Uvidi, Izvještaj) — add these so all screens are reachable; style as white chips.
- Calendar/Insights/Report are pushed views with the back chevron.

## Privacy and safety

- No analytics, no crash reporting SDKs, no network except Open-Meteo.
- Store transcripts locally only; allow deleting a record and "Obriši sve podatke" in Settings.
- Every insight and the PDF carry: „Zapažanja iz dnevnika, nisu dijagnoza.“
- Seizure entries: if text mentions a seizure longer than 5 minutes, show a static banner „Napad duži od 5 minuta je hitno stanje: pozovi 124.“ (Montenegro emergency number 124; 112 also works.) No other medical advice.
