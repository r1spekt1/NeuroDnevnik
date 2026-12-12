# 04 — Insights (statistics, not AI)

Insights are computed with simple, checkable statistics so the numbers the doctor sees can be verified. AI is used only for extraction.

## Inputs

For each attack `a` on day `d`:

- `sleepBefore(a)` = `DailyContext(d).sleepHours` (the night before day `d`).
- `pressureDrop(a)` = `DailyContext(d).pressureChange24hHpa < -5`.
- `hrBefore(a)` = mean resting HR of `d` (seed) or HR samples in the 6 h before `a.start` (HealthKit).
- Medication effect from `MedicationIntake.effect`.

## Rules

- Window = the selected period (default: last 3 months up to `today`).
- Show insights only if the window has **≥ 8 attacks**. Otherwise one card: „Za uvide treba najmanje 8 zapisa. Do sada: N.“
- Every card shows a count "X od Y" plus a one-line explanation. No percentages without counts.

## Cards (order and copy as in the mockup)

1. **SAN** (jade, large): `X = #attacks with sleepBefore < 6 h`, `Y = #attacks` → „X od Y napada nakon noći kraće od 6 sati“. Bars: `< 6 h` = X, `6 h i više` = Y − X. Show only if X/Y ≥ 0.5 **and** the attack rate after short nights is at least 2× the rate after normal nights:
   - `rateShort = X / #days with sleep < 6 h`, `rateNormal = (Y − X) / #days with sleep ≥ 6 h`.
   - Optional sub-line in small text: „Napad nakon kratke noći u {rateShort}% dana, inače {rateNormal}%.“
2. **PRITISAK** (cobalt): `X = #attacks with pressureDrop`, „X od Y — u danima pada pritiska“. Show if X ≥ 3.
3. **TERAPIJA** (lilac): for the most used acute medication: `helped = effect in (full, partial)`, „{helped} od {taken} — puta pomogao {name}“.
4. **INTENZITET** (ice): if a prophylaxis plan exists with `since` inside the window: mean intensity before vs from `since`, „Prosjek pao sa {before} na {after} od početka profilakse“ (or „porastao“). Format with a decimal comma, one decimal.

On the seed data the engine must output exactly: SAN 11 od 14, PRITISAK 6 od 14, TERAPIJA 9 od 12 (sumatriptan), INTENZITET 6,8 → 5,8. Write these as unit tests against `expected_stats` in `demo_seed.json`.

## Patterns (deeper statistics)

Computed by `InsightsEngine.compute` over the same window as the cards, except the month trend on Insights, which always looks 6 months back. All are counts from the diary, not percentages. On Insights they come after the four cards; the filters show them under: San (pair), Vrijeme (part of day, weekday, pair), Terapija (months, medications). The report shows them as small charts (see Report).

- **PO MJESECIMA:** attacks and mean intensity per calendar month; a leading partial month is dropped (as for weekly buckets). Months from the start of prophylaxis are solid. Seed, 6 months: jun–nov `5,5,3,3,4,6`, intensity `7,0 7,0 7,3 6,7 6,0 5,7`.
- **LIJEKOVI:** every acute medication, „{helped} od {taken}“, most taken first (the first one is the TERAPIJA card). Shown when there are at least two. Seed, 3 months: sumatriptan 9 od 12, ibuprofen 2 od 2.
- **DOBA DANA:** start time in 6-hour parts (noć 0–6, jutro 6–12, popodne 12–18, veče 18–24); the card names the most frequent part. Seed, 3 months: `0,7,6,1` → „7 od 14 napada počinje ujutru“.
- **DAN U SEDMICI:** start weekday, Monday first. Seed, 3 months: `2,0,1,9,1,0,1` → „9 od 14 … u četvrtak“.
- **ZAJEDNO:** for each attack, the set of factors = „malo sna“ (sleep < 6 h), „pad pritiska“ (drop > 5 hPa, or reported „promjena vremena“) and the other reported triggers; the pair present before the most attacks (at least 2). Seed, 3 months: malo sna + pad pritiska, 6 od 14.
- **TRAJANJE:** mean duration per attack type (known durations only), shown when there are at least two types. Seed, 3 months: migrena 4,4 h (8), sa aurom 6 h (4), glavobolja 2 h (2).

## Calendar colors

- blaga (mild): intensity 1–4 → `#2F4A63`
- srednja (moderate): 5–7 → cobalt `#1A5FA8`
- jaka (severe): 8–10 → ice `#C3DCEF` with graphite text
- unknown intensity → outline ring only (1.5 pt, muted)
- Multiple attacks on a day → use the max intensity.

## Month stats (calendar)

- „{n} napada u {month}“ and „prosječan intenzitet“ = mean of non-nil intensities (one decimal, comma).

## Report numbers

For the chosen period (1/3/6 months), as charts with little text (the same `ReportPaper` is the in-app preview in one column and the A4 PDF in two columns):

- tiles: attack count, mean intensity, mean duration in hours (one decimal, known durations only), count of the most used acute medication;
- weekly counts (Mon–Sun buckets, Swift Charts bars);
- columns: attacks and mean intensity per month (solid from the start of prophylaxis), part of day, weekday;
- bars: „Uz napad“ = `factorCounts` (how many attacks had „malo sna“, „pad pritiska“ or a reported trigger, at most 4), „Lijek pomogao“ (helped / taken), „Trajanje po tipu“;
- one line: prophylaxis name and start, intensity before → after;
- PDF only: the table of the last 10 attacks (older ones are counted), so the page with its disclaimer always fits on one A4 sheet.

The QR code stays a short text summary (a PDF of ~30 KB does not fit in a QR code). Its „Uz napad“ line uses the same `ReportData.topFactors` as the chart, so both always name the same factors with the same counts.

The report (preview and PDF) uses the system font (SF Pro, `ND.F.paper`) instead of Archivo/Anton: it is a printed document for the doctor, so it favors plain legibility over the app's display style.
