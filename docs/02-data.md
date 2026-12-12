# 02 — Data

## Sources, types, update frequency

| Source | Type | Data | When the app fetches | iOS API |
| --- | --- | --- | --- | --- |
| User entry | unstructured | voice → text, or typed text | on every attack | `SFSpeechRecognizer` (`hr-HR`), `TextField` |
| Watch / phone | structured | sleep (asleep minutes per night), resting heart rate, steps | sleep: once a day (first app open after 05:00); HR + steps: hourly when app is open, and on each attack | HealthKit (`HKSampleQuery` / `HKStatisticsCollectionQuery`) |
| Open-Meteo API | structured | hourly `pressure_msl`, `temperature_2m`, `relative_humidity_2m` | on each attack + once a day; model updates every ~3 h for our region | `URLSession`, no API key |
| Therapy | structured | prophylaxis name, dose, time, taken yes/no | by schedule, daily | local (SwiftData) |
| Medication dictionary | reference | INN + aliases | bundled; real source CInMED register (monthly), updated with app versions | `data/medications_me.json` |

Open-Meteo request (forecast endpoint, includes the last days):

```
GET https://api.open-meteo.com/v1/forecast
  ?latitude=42.44&longitude=19.26
  &hourly=pressure_msl,temperature_2m,relative_humidity_2m
  &past_days=2&forecast_days=1&timezone=Europe%2FPodgorica
```

`past_days` max is 92. For history use `https://archive-api.open-meteo.com/v1/archive?...&start_date=…&end_date=…` (same `hourly` params). Round lat/lon to 2 decimals. Cache responses in SwiftData (`WeatherHour`).

## SwiftData models

```swift
enum AttackType: String, Codable, CaseIterable { case migraine, migraineWithAura, headache, aura, seizure, other }
enum MedEffect: String, Codable { case none, partial, full, unknown }
enum EnteredBy: String, Codable { case patient, caregiver }

@Model final class Attack {
    var id: UUID
    var createdAt: Date
    var start: Date?            // nil = not said → ask
    var durationMinutes: Int?   // nil = ask later
    var type: AttackType
    var intensity: Int?         // 1…10
    var aura: Bool
    var symptoms: [String]      // Montenegrin, lowercase, e.g. "vidna aura"
    var triggers: [String]      // reported by the user, e.g. "malo sna"
    var rawText: String         // the original transcript, always kept
    var extractor: String       // "foundation-models" | "rules" | "manual"
    var enteredBy: EnteredBy
    @Relationship(deleteRule: .cascade) var medications: [MedicationIntake]
}

@Model final class MedicationIntake {
    var name: String            // INN from the dictionary when matched
    var dose: String?           // "50 mg"
    var effect: MedEffect
    var takenAt: Date?
}

@Model final class DailyContext {     // one row per calendar day
    @Attribute(.unique) var day: Date // startOfDay
    var sleepHours: Double?           // the night BEFORE this day
    var restingHR: Int?
    var steps: Int?
    var pressureMslHpa: Double?       // daily mean
    var pressureChange24hHpa: Double? // today mean − yesterday mean
    var prophylaxisTaken: Bool
    var source: String                // "healthkit" | "open-meteo" | "demo"
}

@Model final class TherapyPlan {
    var name: String; var dose: String; var timeOfDay: DateComponents; var since: Date
}
```

(Use the store's file protection `.complete`. If `[String]` attributes cause trouble in SwiftData, store them as a single `String` joined by "|".)

## Extraction schema (`AttackDraft`)

The extractor returns a draft, the confirm screen edits it, saving creates an `Attack`.

```swift
import FoundationModels

@Generable
struct AttackDraft {
    @Guide(description: "Attack type. One of: migraine, migraine_with_aura, headache, aura, seizure, other. Use null if the text describes no attack.")
    var type: String?
    @Guide(description: "Start as minutes relative to 'now' (negative = in the past). Example: 'od pola osam' when now is 07:35 → -5. 'od jutros' → start of morning 08:00. null if not said.")
    var startOffsetMinutes: Int?
    @Guide(description: "Pain intensity 1-10 only if the user said a number or word for it ('šestica' = 6, 'jaka' = 8). Otherwise null.", .range(1...10))
    var intensity: Int?
    @Guide(description: "Duration in minutes only if said. Otherwise null.")
    var durationMinutes: Int?
    var aura: Bool
    @Guide(description: "Symptoms in Montenegrin, lowercase, short: vidna aura, jednostrana bol, pulsirajuća bol, mučnina, povraćanje, osjetljivost na svjetlo, osjetljivost na zvuk, ukočenost, trzanje, bez reakcije")
    var symptoms: [String]
    var medications: [MedicationDraft]
    @Guide(description: "Triggers the user mentioned, Montenegrin: malo sna, stres, alkohol, promjena vremena, preskočen obrok, dehidracija, ekran, menstruacija")
    var triggers: [String]
    var enteredByCaregiver: Bool
}

@Generable
struct MedicationDraft {
    @Guide(description: "Medication name as said; it will be matched to the dictionary")
    var name: String
    var dose: String?
    @Guide(description: "Effect if said: none, partial, full; otherwise unknown")
    var effect: String
}
```

Post-processing (both extractors): map `name` to the dictionary INN (`data/medications_me.json`, diacritics- and case-insensitive, inflection by prefix match ≥ 6 chars); clamp intensity 1–10; resolve `startOffsetMinutes` against `now`; drop unknown enum values to `nil`; if `type == nil` and no symptoms and no meds → "Nisam prepoznao napad" (no record).

### Foundation Models prompt

Instructions (English, the input text stays Montenegrin):

```
You extract a structured migraine/seizure diary record from a short spoken note in Montenegrin (Serbo-Croatian, Latin script).
Rules: Only fill a field if the user said it. Never guess intensity or duration. Times: convert to minutes relative to NOW.
Symptoms and triggers: short Montenegrin phrases from the allowed list when possible.
NOW = {yyyy-MM-dd HH:mm}. Known medications of this user: {sumatriptan 50 mg, propranolol 40 mg}.
```

Prompt = the transcript. Call `session.respond(to: transcript, generating: AttackDraft.self)` with a fresh session per entry; timeout 8 s → fallback. Check `SystemLanguageModel.default.availability` first, and also `supportsLocale(Locale(identifier: "hr_HR"))` (Serbian/Croatian are not officially supported languages; the model may still work — try it, keep the fallback).

## Rule-based fallback (`RuleBasedExtractor`)

Deterministic, in Swift, < 0.5 s. Normalize: lowercase, strip diacritics for matching (keep originals for display).

- **Type:** "aura|cik-cak|zvjezdic|treperen|vidim" → aura=true; + pain words → migraine_with_aura, without pain → aura. "migren" → migraine. "glavobolj|boli me glava|boli glava" → headache (if also "jednostran|lijeva strana|desna strana|pulsira" and "mučnin|svjetlo" → migraine). "napad|grč|trza|ukoč|pao je|nije reagovao" → seizure.
- **Intensity:** digits 1–10 near "jačin|intenzit|od deset|/10"; words: "jedinica…desetka" (1–10), "dvojka, trojka, četvorka, petica, šestica, sedmica, osmica, devetka, desetka", "blag" → nil (don't guess), "jak|užasn|nepodnošljiv" → nil (ask).
- **Start:** "od pola X" → X:30 − 1h (e.g. "od pola osam" → 07:30); "od X (ujutru|uveče)"; "prije N (minuta|sat|sata|sati)"; "od jutros" → 08:00; "sinoć|juče uveče" → yesterday 22:00; "u X" → X:00. Number words: jedan…dvanaest, pola. Else start = now.
- **Duration:** "trajal[ao] N (sat|sati|sata|minut)"; "od X do Y".
- **Medications:** dictionary aliases; dose regex `(\d+[.,]?\d*)\s*(mg|miligram)` or number words "od četiristo" → 400 mg; effect: "pomogao|pomoglo|prošlo" → full, "malo pomog|djelimično" → partial, "nije pomog|ništa" → none.
- **Symptoms:** keyword table (mučnin→mučnina, povraća→povraćanje, svjetl→osjetljivost na svjetlo, zvuk|buk→osjetljivost na zvuk, pulsir→pulsirajuća bol, lijev|desn|jedna strana→jednostrana bol, ukoč→ukočenost, trza→trzanje, nije reagovao→bez reakcije).
- **Triggers:** "spavala|spavao|sna|nespavan" + number < 6 or "malo|ništa|skoro" → malo sna; stres; vino|pivo|alkohol → alkohol; vrijeme|pritisak → promjena vremena; preskočila|nisam jela|doručak → preskočen obrok; vode|žed → dehidracija; ekran|kompjuter → ekran.
- **Caregiver:** "sin|kćerka|ćerka|dijete|on je|ona je imala" → caregiver.

Both extractors are tested against `data/test_utterances.json`.

## Demo data (`data/demo_seed.json`)

Synthetic, deterministic, consistent with the mockups. Persona Ana P., 29, migraine with aura, Podgorica (42.44, 19.26). Data 2026-05-15 … 2026-11-15 (6 months, 29 attacks, 185 days); the default 3-month window is 2026-08-15 … 2026-11-15 and its numbers below did not change when the older months were added. Prophylaxis propranolol 40 mg at 08:00 since 2026-10-01; acute sumatriptan 50 mg.

- `attacks`: 29 attacks; 14 in the 3-month window (weekly counts from the week of Aug 17: 1,0,1,1,0,1,1,1,1,0,1,2,4). November: 2, 5, 9, 12, 13, 15.
- `daily_context`: 185 days (93 in the 3-month window) with `sleep_hours` (night before), `resting_hr`, `steps`, `pressure_msl_hpa`, `pressure_change_24h_hpa`, `propranolol_taken`.
- `expected_stats` — what the app must compute from this data (use as unit-test oracle):
  - 14 attacks; average intensity 6.07 (shown "6,1"); before prophylaxis 6.75 ("6,8"), from 2026-10-01 5.80 ("5,8")
  - average duration 4.5 h; 11 of 14 attacks after a night < 6 h; 6 of 14 on days with pressure drop > 5 hPa
  - sumatriptan taken 12×, helped (full or partial) 9×
  - 22 short nights and 14 pressure-drop days in total (needed for the relative comparison)
  - November: 6 attacks, average intensity 5.67 → the app shows **5,7** (the mockup says 5,8: the app's computed value wins)
  - deeper statistics (docs/04-insights.md › Patterns): keys starting with `3m_` (3-month window) and `6m_` (6 months)
- The older months (May–Aug) were generated once by a deterministic script: about 5 attacks a month before prophylaxis, mean intensity ≈ 7, triggers also include „menstruacija“, „stres“, „vrućina“, „alkohol“, „preskočen obrok“; one attack without intensity and one without duration (as when the user does not say it).

"Today" in the demo is **Sunday, 15 November 2026, 07:12**. Add a debug setting `demoToday` (default on when demo data is loaded) so Home/Calendar render as on the mockups; when off, use the real date.

## Datasets for development/validation (not bundled)

- PMData (Simula; CC BY 4.0) — real Fitbit sleep/HR/self-reports, 12 people × ~3 months.
- Common Voice 25.0 Serbian (CC0; 7.6 validated h) — test speech recognition.
- Seizure Diary + Heart Rate, Wearable Seizure Forecasting Pilot (Univ. Melbourne, figshare) — real self-reported seizure timing + HR (license not stated: check before use).
- ICHD-3 (headache classification), ILAE 2025 (seizure classification) — field values.
- CInMED lists of approved medicines (monthly PDF) — dictionary source.
- No open dataset of free-text attack descriptions exists → we build a synthetic one (`data/test_utterances.json` is the seed of it).
