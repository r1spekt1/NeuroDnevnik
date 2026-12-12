# 01 — Product

## One-liner

**Neuro Dnevnik** — „Dnevnik napada koji razumije govor.“ A person with migraine (later: epilepsy) says what happened, the app makes a clean record on the phone, links it with sleep, heart rate and weather, shows possible triggers, and gives the neurologist a one-page overview.

## Problem

- Neurologists decide therapy mostly from the patient's memory and paper diaries, which are filled in late, partially, or not at all.
- Triggers (short sleep, pressure drops, missed meals, stress, alcohol, skipped medication) stay invisible because nobody logs context next to each attack.
- In a video-EEG study only 24.1% of seizures were self-reported (Schulze-Bonhage et al., 2023), and nocturnal ones least often.
- Scale: about 3.1 billion people have headache disorders (WHO, 2021 data); migraine is the 3rd cause of DALYs. About 50 million people have epilepsy. In Montenegro (GBD 2021) about 90,944 people have migraine and about 2,071 have epilepsy.

## How the idea came about (for the presentation)

The course offered two areas (Zelena agenda, Neurologija). We picked neurology and looked for a problem where AI really helps rather than decorates. The attack diary fit: doctors ask for it, patients keep it poorly, and the input is free text — exactly what language models are good at. On-device processing follows from the data being health data.

## Users (personas are fictional)

| Persona | Who | Needs | Today |
| --- | --- | --- | --- |
| **Ana, 29** (primary, MVP) | accountant, migraine with aura, 4–6 attacks/month | find out what triggers attacks and whether the new therapy works | keeps a diary for two weeks, then gives up |
| Milan, 46 | father of a child with epilepsy | quick entry during a seizure, therapy overview | notes in messages, on paper, in his head |
| dr Jovanović | neurologist | see number and severity of attacks in 2 minutes | gets incomplete notebooks |

## Scope

### MVP (must, for tomorrow)

1. **Quick voice entry** ("Napad sada"): hold-to-talk, live transcript, works offline; text entry as alternative.
2. **Extraction** of a structured record from speech/text (Foundation Models, rule-based fallback).
3. **Confirm screen** ("Provjeri zapis"): extracted fields, edit any field with one tap, "Nije rečeno" for missing ones, save.
4. **Home** ("Tvoj dan"): today's sleep, pressure trend, therapy reminder, last records, big "Napad sada" button.
5. **Calendar**: month grid colored by intensity, month stats, day detail.
6. **Insights**: sleep, pressure, medication effect, intensity trend; computed by statistics, with numbers; shown only with ≥ 8 attacks.
7. **Doctor report**: 1/3/6-month period, one-page PDF (ImageRenderer), share sheet, QR with text summary.
8. **Demo data** loader (`data/demo_seed.json`).
9. **Context**: sleep, resting HR and steps (HealthKit if available, otherwise demo data); pressure from Open-Meteo (fallback: demo data).

### Should (if time allows)

- Follow-up question for missing duration ("Kad je bol prestala?") via local notification after 4 h.
- Therapy reminder (local notification at 08:00) and "uzeto" toggle.
- Attack detail screen with edit and delete.
- Settings: name, prophylaxis, load/clear demo data, "O aplikaciji" + disclaimer.
- Onboarding: 3 short pages + permission requests (microphone, speech, HealthKit, location, notifications).

### Later (not tonight)

- Epilepsy mode (ILAE 2025 seizure types), caregiver entry ("unio: njegovatelj").
- Android / Flutter port, whisper.cpp + llama.cpp with a fine-tuned model (LoRA on HPC), SQLCipher.
- Apple Watch quick entry, widgets.

## Functional requirements

- FR1 Enter an attack by voice or text in under 30 s.
- FR2 Automatically extract type, start time, intensity, duration, aura, symptoms, medications (+effect), triggers.
- FR3 Every extracted field can be edited by hand; missing fields are marked, never guessed.
- FR4 Log therapy (prophylaxis) and reminders.
- FR5 Import sleep, heart rate, steps (HealthKit) and pressure (Open-Meteo).
- FR6 Show calendar, trends and insights with numbers.
- FR7 Export a PDF report for a chosen period and share it; show QR summary.

## Non-functional requirements

- NFR1 Privacy: processing on device; no server; health data leaves only as a PDF the user shares. (Full SQLCipher encryption is "later"; tonight rely on iOS Data Protection `.complete` for the store file.)
- NFR2 Works offline (except refreshing weather).
- NFR3 Record ready ≤ 5 s after speech ends on a recent iPhone; fallback ≤ 0.5 s.
- NFR4 Usable during an attack: one big button, dark, low-brightness UI, no mandatory fields.
- NFR5 No diagnosis; clear disclaimer on insights and report.
- NFR6 Accessibility: Dynamic Type for body text, VoiceOver labels on icons/buttons, contrast ≥ 4.5:1.

## Data types (for the course: "strukturirani vs nestrukturirani")

- **Unstructured:** voice and free text from the user — the main source.
- **Structured:** time series of sleep, heart rate, steps (HealthKit), pressure/temperature/humidity (Open-Meteo), medications (dictionary from the CInMED register).
- The core method turns unstructured input into a structured record so both can be joined and analysed.
