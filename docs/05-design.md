# 05 — Design (brand + every screen)

Source of truth: `design/mockups.html` (exact CSS) and `design/screens/*.png` (rendered at 2×, each PNG = 430×904 pt incl. a device frame; the screen inside is 404×878, real iPhone 393×852 → scale nothing, just use safe areas). Overview: `design/screens/_overview.png`.

## Brand

- **Name:** Neuro Dnevnik. **Tagline:** „Dnevnik napada koji razumije govor.“
- **Voice:** calm, short, second person singular („Drži i reci šta se dešava“, „Provjeri zapis“). Never alarming, never diagnostic.
- **Look:** dark graphite screens, big condensed uppercase headings (Anton), rounded colored tiles (26–28 pt radius), white pill chips, one strong cobalt action at the bottom. Medical but not clinical.
- **App icon:** graphite `#0F1D2B` background, a cobalt rounded square with a white EEG/heartbeat line (flat line → two spikes → flat), or the letters "ND" in Anton, white. Generate a 1024×1024 PNG in code or with SF Symbols-like drawing; keep it simple.

## Color tokens (Pharma palette)

| Token | Hex | Use |
| --- | --- | --- |
| `graphite` / `bg` | `#0F1D2B` | screen background, dark text on light surfaces |
| `surface` | `#182A3B` | dark cards (live transcript) |
| `line` | `#2A3F53` | dividers, dashed rule, inactive waveform |
| `text` | `#F4F7F8` | primary text on dark ("clinic") |
| `muted` | `#8EA2B4` | secondary text on dark |
| `clinic` | `#F4F7F8` | white cards, chips |
| `cobalt` | `#1A5FA8` | primary action, active chip, "srednja" intensity |
| `jade` | `#147A5E` | sleep, positive/info tile, "Bez interneta" chip |
| `ice` | `#C3DCEF` | light tile (graphite text), "jaka" intensity, "kasnije" pill |
| `lilac` | `#6E4BA8` | pressure/therapy tile, avatar |
| `mild` | `#2F4A63` | "blaga" intensity |
| `futureDay` | `#4F6578` | calendar days in the future |
| `cardMuted` | `#5A6B7A` | secondary text on white cards |
| `cardLine` | `#DCE4EA` | dividers on white cards |
| `bezel` | `#070C12` | (mockup frame only) |

White text on cobalt/jade/lilac; graphite text on ice/clinic. Contrast checked for these pairs.

## Typography

Fonts are in `design/fonts/` (SIL OFL, bundle them; register in Info.plist `UIAppFonts`). PostScript names: `Anton-Regular`, `ArchivoRoman-Regular`, `ArchivoRoman-SemiBold`, `ArchivoRoman-Bold`.

| Style | Font | Size (pt) | Notes |
| --- | --- | --- | --- |
| `display` | Anton | 62 (56 on Confirm) | UPPERCASE, line height 0.95, tracking +0.3 |
| `timer` | Anton | 120 | recording timer |
| `ctaTitle` | Anton | 30 (26 inside white CTA) | UPPERCASE |
| `bigNumber` | Anton | 40 (34 in small tiles, 46 in the sleep card, 22 in report stats) | |
| `hello` | Archivo SemiBold | 19 | |
| `title` | Archivo Bold | 21 (tile value), 17 (day card) | |
| `body` | Archivo Regular | 18 (list item), 20 (transcript, line height 1.45), 16 (field value SemiBold) | |
| `caption` | Archivo Regular | 13 (sub, chip SemiBold), 12 (meta) | |
| `label` | Archivo Bold | 11, UPPERCASE, tracking 0.6–0.8 | card labels (SAN, SIMPTOMI) |

Use `Font.custom(name, size:relativeTo:)` so body text scales with Dynamic Type; keep display sizes fixed.

## Spacing and shape

- Screen padding: 20 pt horizontal; content starts 8 pt under the status bar; vertical gap 14–16 pt between blocks.
- Radii: tiles 26, CTA 28, white cards 26, inner white CTA 22, paper (report) 22, chips/pills capsule, avatar circle 40.
- Tiles: 150×168 (horizontal scroll, the 3rd one cut off at the edge), 2-up tiles 118 (calendar) or 150 (insights) high.
- Dashed rule: 1 pt, `line`, dash 4/4, under the display title on Home.
- Shadows: none, except the stop button rings (cobalt 35% 12 pt + 15% 26 pt).

## Components

- **Chip:** capsule, 8×14 padding, 13 pt SemiBold; default clinic bg + graphite text; active cobalt + white; jade variant ("Bez interneta").
- **Tile:** colored rounded rect, top row = 32×32 icon well (white 18% alpha, radius 10) + optional badge (white 90%, graphite 11 pt Bold, capsule), bottom = value (21 Bold) + key (13, 90% alpha).
- **ListItem:** title 18 Regular, meta 12 muted, trailing "→" 22, bottom divider `line`.
- **CTA:** cobalt, radius 28, padding 20/20/20/24; left Anton title 30 + caption 13 (85% alpha); right white circle 60 with cobalt SF Symbol (`mic`, `square.and.arrow.up`). Variant: cobalt container with an inner white card (Confirm: "SAČUVAJ ZAPIS" + graphite circle 52 with white `checkmark`).
- **FieldRow** (on white card): label 11 Bold uppercase `cardMuted`, value 16 SemiBold graphite (muted Regular when "Nije rečeno"); trailing pill: "Dodaj" (cobalt) or "kasnije" (ice).
- **Avatar:** 40 circle lilac, initial 16 Bold white.
- Icons: SF Symbols — `moon.fill` (sleep), `waveform.path.ecg` (pressure tile uses a pulse line), `pills` (therapy), `mic.fill`, `chevron.down`, `chevron.left`, `checkmark`, `square.and.arrow.up`, `arrow.right`.

## Screens

### 1. Home — „Tvoj dan“ (`home.png`)
- Top row: „{Weekday}, {d}. {month}“ (15 SemiBold muted) + avatar (→ Settings). No greeting line.
- Display „TVOJ DAN“, dashed rule.
- Three big navigation buttons (NavTile: `surface`, radius 22, min 80 high, ice SF Symbol over an Anton 20 label): KALENDAR · UVIDI · IZVJEŠTAJ. The mockup had a chip row Danas · Sedmica · Mjesec · Terapija.
- Tiles (horizontal scroll): jade SAN „5 h 10 min / san noćas“ with badge „manje“ when < 6 h (or < personal mean − 1 h); lilac PRITISAK „1006 hPa / pritisak“ badge „pada“ when 24 h change < −3 hPa („raste“ > +3); ice TERAPIJA „08:00 / propranolol“ (tap → therapy sheet with the „Danas uzeto“ toggle; show „uzeto ✓“ badge after).
- Label POSLJEDNJI ZAPISI, then the last 3 attacks as AttackRow cards (`surface`, radius 20): intensity number in Anton on a 48 pt square in its calendar color, type in Anton 22 uppercase, „{d}. {month} · {trajanje}“ muted, chevron. Tile values are Anton 28; tiles 136 high.
- Bottom CTA „NAPAD SADA / Dodirni i reci šta se dešava“: tap opens Quick entry, recording.

### 2. Quick entry — „Brzi unos“ (`unos.png`)
- Full-screen cover. Top: `chevron.down` (dismiss/cancel) left, chip „Bez interneta“ (jade) right, only when on-device recognition is used.
- „Brzi unos · snimam“ (13 muted), timer „0:12“ (Anton 120).
- Waveform: 30 bars, 6 pt wide, 6 pt gaps, radius 3; spoken part `ice`, remaining `line`; heights driven by audio level.
- Live transcript card (`surface`, radius 26): label „TRANSKRIPT UŽIVO“ (ice), text 20, blinking ice cursor.
- Stop button: white circle 96 with cobalt rounded square 30 (radius 8), cobalt rings. Caption „Dodirni kad završiš“ (tap to stop).
- Hold-to-talk: recording while the finger is down; release → stop → extraction → Confirm. Also support tap-to-start/tap-to-stop. A keyboard icon switches to text entry (TextEditor in the same card, „Gotovo“ button).
- Max 60 s; dim, no bright elements.

### 3. Confirm — „Provjeri zapis“ (`potvrda.png`)
- Top: back chevron, avatar. „Iz tvog unosa · {HH:mm}“, display „PROVJERI ZAPIS“ (56).
- Chips: type (active cobalt), start time, main medication. Tap a chip to edit it.
- White card with FieldRows: Simptomi, Mogući okidač, Intenzitet („Nije rečeno“ + „Dodaj“ → 1–10 slider sheet), Trajanje („Pitaću te popodne“ + „kasnije“ when nil → schedule a notification in 4 h). Any row tap → edit sheet.
- The whole transcript on a dark `surface` card labelled TRANSKRIPT (the mockup had a 2-line quote; the full text lets the user check what was heard).
- Bottom: cobalt container + white inner CTA „SAČUVAJ ZAPIS“ with graphite check circle.
- If no attack was recognized: display „NISAM PREPOZNAO NAPAD“, text „Pokušaj ponovo ili unesi ručno.“, buttons „Ponovo“ / „Ručni unos“.

### 4. Calendar — „Novembar“ (`kalendar.png`)
- „Kalendar · {year}“ + display month name, avatar. Month swipe left/right.
- Chips: Svi napadi · Migrena · Aura (filters).
- Grid Mon-first, weekday letters P U S Č P S N; day pills 38 high, colored by intensity (see 04-insights), today ring 2 pt white, future days `futureDay`.
- Legend: blaga / srednja / jaka.
- Two tiles: jade „{n} / napada u {month}“, lilac „{avg} / prosječan intenzitet“.
- Selected day card (white): „DANAS · 07:30“, „Migrena sa aurom · 6/10“, „Sumatriptan · trajala 5 h“. Tap → detail.

### 5. Insights — „Uvidi“ (`uvidi.png`)
- „3 mjeseca · {n} napada“ + display „UVIDI“, avatar. Chips: Sve · San · Vrijeme · Terapija (filter cards).
- Jade large card: label SAN, „11 OD 14“ (Anton 46), „napada nakon noći kraće od 6 sati“, two bars (white / white 40%).
- Two tiles: cobalt PRITISAK „6 od 14 / u danima pada pritiska“; lilac TERAPIJA „9 od 12 / puta pomogao sumatriptan“.
- Ice card INTENZITET „Prosjek pao sa 6,8 na 5,8 od početka profilakse“.
- Footer: „Zapažanja iz dnevnika, nisu dijagnoza.“

### 6. Report — „Izvještaj“ (`izvjestaj.png`)
- „Za kontrolu kod neurologa“ + display „IZVJEŠTAJ“, avatar. Period chips: 1 mjesec · 3 mjeseca (default) · 6 mjeseci.
- Paper preview (white, radius 22): „Neuro Dnevnik · izvještaj“, „{Ime} {P.} · {from} – {to}“; 3 stat boxes (ice): napada, prosj. intenzitet, {acute}×; „Napadi po sedmici“ bar chart (cobalt), then the charts listed in docs/04-insights.md › Report. The paper uses the system font (SF Pro), not Archivo/Anton.
- CTA „PODIJELI PDF / ili prikaži QR kod ljekaru“ with share icon → ShareLink of the generated PDF. Long-press or a secondary chip „QR kod“ → sheet with a QR (text summary).
- PDF page (A4, light): same content plus the table of attacks (date, type, intensity, duration, medication, effect) and the disclaimer.

### Extra screens (not in mockups — keep the same style)
- **Onboarding** (3 pages, graphite): display titles „GOVORI, NE KUCAJ“, „SVE OSTAJE NA TELEFONU“, „PREGLED ZA LJEKARA“, one line each, cobalt CTA „DALJE“ / „DOZVOLI PRISTUP“ → permission requests in order: microphone + speech, HealthKit, location, notifications.
- **Attack detail:** display type, chips (date, intensity, duration), white card with all fields + medications with effect, transcript, context of that day (sleep, pressure change, HR), „Uredi“ and „Obriši“ (destructive, confirmation).
- **Settings:** name, therapy plan, „Učitaj demo podatke“, „Obriši sve podatke“, toggle „Demo datum (15. 11. 2026)“, „O aplikaciji“ with disclaimer, extractor status („AI na telefonu: dostupan / nije dostupan, koriste se pravila“).
- **Empty states:** Home without records: „Još nema zapisa. Kad napad krene, drži dugme ispod.“ Insights < 8: see 04-insights.

## Month and weekday names (Montenegrin)

januar, februar, mart, april, maj, jun, jul, avgust, septembar, oktobar, novembar, decembar. Weekdays: ponedjeljak, utorak, srijeda, četvrtak, petak, subota, nedjelja. Use a fixed table (the `sr_Latn_ME` locale formatter may give ekavian forms).
