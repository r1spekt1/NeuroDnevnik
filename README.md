# Neuro Dnevnik

**Dnevnik napada koji razumije govor.** iOS aplikacija za osobe s migrenom (kasnije i epilepsijom): kažeš šta se desilo tokom napada, a aplikacija od toga na telefonu napravi strukturiran zapis, poveže ga sa snom, pulsom i vremenskim pritiskom, pokaže jednostavna zapažanja i napravi PDF od jedne strane za neurologa.

Projekat za predmet FIST3ST Savremene tehnologije.

| Tvoj dan | Brzi unos | Provjeri zapis |
| --- | --- | --- |
| ![Home](docs/screenshots/home.png) | ![Brzi unos](docs/screenshots/unos.png) | ![Provjeri zapis](docs/screenshots/potvrda.png) |
| **Kalendar** | **Uvidi** | **Izvještaj** |
| ![Kalendar](docs/screenshots/kalendar.png) | ![Uvidi](docs/screenshots/uvidi.png) | ![Izvještaj](docs/screenshots/izvjestaj.png) |

PDF za ljekara (jedna A4 stranica): [`docs/screenshots/izvjestaj-pdf.png`](docs/screenshots/izvjestaj-pdf.png)

## Šta aplikacija radi

- **Napad sada:** jedno veliko dugme, snimanje govora (Apple Speech, `hr-HR`), transkript uživo, talasni oblik, tajmer. Ako mikrofon ili govor nisu dozvoljeni, unos se kuca.
- **Izdvajanje zapisa na telefonu:** tip napada, početak, intenzitet, trajanje, aura, simptomi, lijekovi (s dozom i efektom), okidači, ko je unio. Sistem pravila radi uvijek; Apple Foundation Models se koristi kad je dostupan (iPhone 15 Pro ili noviji, Apple Intelligence uključen), uz timeout od 8 s.
- **Model ne pogađa:** šta nije rečeno ostaje „Nije rečeno“ uz „Dodaj“; za trajanje aplikacija pita kasnije (lokalna notifikacija za 4 h).
- **Provjeri zapis:** svako polje se mijenja jednim dodirom, pa se zapis čuva.
- **Kalendar:** mjesec obojen po intenzitetu, filteri, statistika mjeseca, detalj dana i napada (izmjena, brisanje).
- **Uvidi:** obična statistika, ne AI (san < 6 h, pad pritiska > 5 hPa, efekat akutnog lijeka, intenzitet prije i poslije profilakse). Prikazuju se tek od 8 zapisa, uvijek uz „Zapažanja iz dnevnika, nisu dijagnoza.“
- **Izvještaj:** period 1/3/6 mjeseci, PDF jedne A4 stranice (ImageRenderer), dijeljenje preko share sheeta, QR kod sa kratkim tekstualnim sažetkom.
- **Kontekst:** san, puls u mirovanju i koraci iz HealthKita (na uređaju), pritisak sa Open-Meteo (lokacija zaokružena na 2 decimale, rezervno Podgorica).
- **Podešavanja:** ime, podsjetnik za terapiju, demo datum, učitavanje demo podataka, brisanje svih podataka, status AI-ja i govora na telefonu.

## Privatnost

Nema sopstvenog servera, naloga ni analitike. Mrežni pozivi: vremenska prognoza (Open-Meteo) i, samo na telefonima bez Apple Intelligence i uz uključen prekidač (Podešavanja › Oblak), tekst zapisa ka Claude API-ju radi izdvajanja polja. San, puls i koraci ne napuštaju telefon; zapisi izlaze još samo kao PDF koji korisnik sam podijeli. SwiftData baza ima iOS Data Protection `.complete`. TestFlight build nosi API ključ sa limitom potrošnje; build iz koda i Simulator zip ga nemaju (vidi `Config/Secrets.example.xcconfig`).

## Preuzimanje

- **iPhone (TestFlight):** https://testflight.apple.com/join/sfx1SF8b — otvori na iPhoneu sa iOS 26+, instaliraj TestFlight pa Neuro Dnevnik.
- **Demo video (55 s):** [Neuro_Dnevnik_demo.mp4](https://github.com/r1spekt1/NeuroDnevnik/releases/download/v1.0/Neuro_Dnevnik_demo.mp4)
- **Simulator:** **[Neuro Dnevnik 1.0 — Release](https://github.com/r1spekt1/NeuroDnevnik/releases/tag/v1.0)**: `NeuroDnevnik-simulator.zip` je gotov build za iOS Simulator (uputstvo za instalaciju je u opisu Releasea). Za iPhone se aplikacija pokreće iz izvornog koda (ispod).

## Pokretanje

Potrebno: macOS sa **Xcode 26** ili novijim, iOS 26 simulator ili iPhone sa iOS 26. Bez dodatnih biblioteka.

```bash
git clone https://github.com/r1spekt1/NeuroDnevnik.git
```

```bash
cd NeuroDnevnik && open NeuroDnevnik.xcodeproj
```

U Xcodeu izaberi šemu **NeuroDnevnik** i simulator (npr. iPhone 17), pa **Run** (⌘R). Pri prvom pokretanju učitavaju se demo podaci (Ana P., 6 mjeseci zapisa, 14 napada u posljednja 3 mjeseca, „danas“ = nedjelja, 15. 11. 2026. u 07:12).

Za pokretanje na telefonu: u *Signing & Capabilities* izaberi svoj tim (HealthKit capability je već uključen).

Simulirani govor (simulator bez mikrofona, snimci ekrana): u šemi dodaj argument `-mockSpeech YES`; aplikacija tada „izgovori“ demo rečenicu.

### Testovi

```bash
xcodebuild test -project NeuroDnevnik.xcodeproj -scheme NeuroDnevnik -destination 'platform=iOS Simulator,name=iPhone 17'
```

- `ExtractorTests`: 15 rečenica iz `data/test_utterances.json` kroz sistem pravila, tačnost po poljima.
- `FoundationModelsExtractorTests`: iste rečenice kroz Foundation Models (preskače se kad model nije dostupan).
- `InsightsEngineTests`: brojevi iz `expected_stats` u `data/demo_seed.json` (11 od 14, 6 od 14, 9 od 12, 6,8 → 5,8 …).

Rezultati i ograničenja: [`NOTES.md`](NOTES.md).

## Demo (≈ 3 min)

1. Home: „Ovo je Anin dan: spavala je 5 h 10 min, pritisak pada, terapija u 08:00.“
2. **NAPAD SADA**, reci: „Aura, cik-cak u lijevom oku od pola osam, uzela sam sumatriptan, noćas sam spavala pet sati.“
3. Provjeri zapis: intenzitet „Nije rečeno“ → Dodaj → 6 → Sačuvaj.
4. Kalendar: današnji dan obojen, statistika mjeseca.
5. Uvidi: „11 od 14 napada nakon noći kraće od 6 sati — statistika, ne AI.“
6. Izvještaj: 3 mjeseca → Podijeli PDF; QR kod.
7. Privatnost: sve je na telefonu, sa interneta stiže samo vremenska prognoza.

## Struktura

```
NeuroDnevnik/
  App/          ulaz u aplikaciju, AppState (demo sat, profil), SwiftData, navigacija
  Design/       Theme (boje, fontovi), formatiranje datuma i brojeva, komponente
  Models/       Attack, MedicationIntake, DailyContext, TherapyPlan
  Services/
    Speech/       SpeechService (Apple Speech hr-HR + mock)
    Extraction/   RuleBasedExtractor, FoundationModelsExtractor, ExtractionService, MedicationDictionary
    Context/      WeatherService (Open-Meteo), HealthService (HealthKit), ContextService
    Insights/     InsightsEngine
    Report/       ReportService (PDF, QR)
    Demo/         DemoSeeder
    Notifications/
  Features/     Home, QuickEntry, Confirm, Calendar, Detail, Insights, Report, Settings
NeuroDnevnikTests/
data/           demo podaci, rječnik lijekova, test rečenice
design/         izvorni dizajn (mockups.html, PNG ekrani, fontovi)
docs/           specifikacija iz handoffa (00–06), screenshotovi
tools/          make_icon.swift (generiše ikonu aplikacije)
```

## Licence

Fontovi Anton i Archivo su pod SIL Open Font License (`design/fonts/*-OFL.txt`). Demo podaci i persone su izmišljeni.
