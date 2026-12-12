# NOTES — stanje, mjerenja, ograničenja

Okruženje u kojem je aplikacija napravljena i testirana: macOS 27.2, Xcode 27.2, iOS 27.2 simulator (iPhone 17), deployment target iOS 26.0, Swift 6, Mac sa Apple siliconom i uključenim Apple Intelligence.

## Tačnost izdvajanja (`data/test_utterances.json`, 15 rečenica)

**Sistem pravila (`RuleBasedExtractor`)** — 15/15 rečenica potpuno tačno.

| Polje | Tačno |
| --- | --- |
| tip | 15/15 |
| početak | 15/15 |
| intenzitet | 15/15 |
| trajanje | 15/15 |
| aura | 15/15 |
| simptomi | 15/15 |
| lijekovi (naziv + doza) | 15/15 |
| efekat lijeka | 15/15 |
| okidači | 15/15 |
| ko je unio | 15/15 |

Važno: pravila su pisana uz ovih 15 rečenica, pa je ovo tačnost na istom skupu na kojem su pravila podešena, ne na novim rečenicama. Za pošten broj treba novi skup rečenica koje nisu korišćene pri pisanju pravila.

**Apple Foundation Models (`FoundationModelsExtractor`)**, u simulatoru (model dostupan):

- 9–10/15 rečenica model odbija sa „May contain sensitive content“ (zavisi od pokretanja), i uz `permissiveContentTransformations` i `useCase: .contentTagging`.
- Sam model: 1/15 rečenica potpuno tačno. Pogađa trajanje kad nije rečeno (npr. 140 min), ostavlja tip prazan i izmišlja lijekove iz liste „poznatih lijekova“ u uputstvu (t07: sumatriptan i propranolol, a u rečenici ih nema).
- Zato `ExtractionService` radi obrnuto od `docs/03-architecture.md`: **pravila su primarna** za vrijeme, brojeve, lijekove i to ko je unio; model samo dodaje tip kad ga pravila nisu našla i simptome/okidače sa dozvoljene liste. U rečenicama na koje model odgovori (5–6 po pokretanju) spojeni rezultat je uvijek tačan; ostale idu na pravila. Ukupno: 15/15. Jedan prolaz kroz 15 rečenica traje 35 s do 3,5 min u simulatoru.
- Na iPhoneu 14 i uređajima bez Apple Intelligence radi samo sistem pravila (Podešavanja › Na telefonu pokazuje status).

## Uvidi (`InsightsEngineTests` nad `demo_seed.json`)

Svi brojevi se računaju iz podataka i slažu se sa `expected_stats`:

- SAN: 11 od 14 napada nakon noći < 6 h (22 kratke noći u 93 dana)
- PRITISAK: 6 od 14 u danima pada > 5 hPa (14 takvih dana)
- TERAPIJA: sumatriptan 12×, pomogao 9× („9 od 12“)
- INTENZITET: 6,8 → 5,8 od početka profilakse (1. 10. 2026)
- Izvještaj: 14 napada, prosjek 6,1, trajanje 4,5 h, sedmice `1,0,1,1,0,1,1,1,1,0,1,2,4`, uz napad „malo sna 11/14, pad pritiska 6/14“
- Dublje statistike (3 mjeseca): doba dana `0,7,6,1`, dan u sedmici `2,0,1,9,1,0,1` (četvrtak 9 od 14), trajanje po tipu 4,4 / 6 / 2 h, lijekovi sumatriptan 9 od 12 i ibuprofen 2 od 2, zajedno „malo sna + pad pritiska“ 6 od 14. Trend po mjesecima gleda 6 mjeseci: jun–nov `5,5,3,3,4,6`, intenzitet 7,0 → 5,7.
- Demo podaci počinju 15. 5. 2026. (29 napada, 185 dana). Mjeseci prije 15. 8. su dodati tako da brojevi za zadana 3 mjeseca ostanu isti. Četvrtak kao najčešći dan je osobina starih demo podataka (napadi u razmaku od 7 dana), ne namjerno postavljen obrazac.
- Izvještaj je u graficima (stubići i trake), sa malo teksta, i na telefonu i u PDF-u. PDF je jedna A4 strana: paneli imaju najviše 4 reda, a tabela napada posljednjih 10 (ostali se samo broje), da napomena „Zapažanja iz dnevnika, nisu dijagnoza.“ uvijek stane. Provjereno za 1, 3 i 6 mjeseci.
- QR kod ostaje tekstualni sažetak: PDF (~30 KB) ne staje u QR (najviše ~3 KB). PDF se šalje dugmetom Podijeli.
- Novembar: 6 napada, prosjek **5,7** (na slici `kalendar.png` piše 5,8; aplikacija prikazuje izračunatu vrijednost, kako handoff traži)

## Odluke

- **Demo sat:** kad je uključen „Demo datum“, aplikacija kreće od nedjelje 15. 11. 2026. u 07:12 i dalje teče u realnom vremenu (kao na slikama).
- **Napad 15. 11. u 07:30 iz demo podataka** je upravo onaj koji se snima u demou. Home ga ne prikazuje dok demo sat ne dođe do 07:30 (kao na `home.png`), a kalendar i uvidi ga računaju (kao na `kalendar.png` i `uvidi.png`, 14 napada). Ako se u demou snimi novi zapis, on je 15. napad, pa se uvidi računaju iznova (npr. 12 od 15). Za demo sa tačno „11 od 14“ poslije snimanja: prije demoa u Kalendaru otvori 15. 11. → zapis → Obriši, pa snimi isti napad.
- **Pritisak na Home ekranu** je iz demo podataka za 15. 11. (994,5 → „995 hPa“), na slici je 1006.
- **Tekstovi** su crnogorski (latinica, ijekavica) direktno u SwiftUI `Text` (ključevi za lokalizaciju); `Localizable.xcstrings` nije napravljen.
- **Boje:** samo paleta iz `design/Theme.swift`; dodate su dvije nijanse koje postoje u `mockups.html` (`#E6ECF0` linije i `#2D3E4E` tekst na papiru izvještaja).
- **Govor:** Apple Speech sa `hr-HR` (srpski/crnogorski ne postoje). „Bez interneta“ se prikazuje samo kad je prepoznavanje na uređaju.

- **Izdvajanje u oblaku (Claude), samo na zahtjev korisnika.** Uređaj bez Apple Intelligence (iPhone 14) inače ima samo pravila. U Podešavanjima › Oblak korisnik može uključiti Claude (`claude-haiku-5-5`, effort `low`, JSON schema; Haiku nema server-side fallback pa se odbijanje vraća na pravila) i upisati svoj Anthropic API ključ (Keychain). Šalje se samo tekst zapisa i trenutno vrijeme. Claude je prvi, pravila popunjavaju samo prazna polja; greška, odbijanje ili > 15 s → pravila. Podrazumijevano isključeno, osim kad build nosi ključ iz `Config/Secrets.xcconfig` (git ga ignoriše; TestFlight build): tada je uključeno. Ključ iz builda može pročitati svako ko ima aplikaciju, zato ključ ima limit potrošnje. Nije isprobano sa pravim ključem na Macu (nema ključa); dugme „Provjeri“ u Podešavanjima šalje jednu rečenicu i javlja rezultat.

## Govor u tekst (izmjereno na iPhoneu 14, iOS 27.2.1)

- Koristi se Apple Speech (`SFSpeechRecognizer`, `hr-HR`) sa djelimičnim rezultatima; na iPhoneu 14 radi **na uređaju** (bez interneta). Srpski, bosanski i crnogorski ne postoje ni u jednom Apple API-ju za govor; najbliži je hrvatski.
- **Pauze:** poslije svake pauze prepoznavač zatvori rečenicu i sljedeći rezultat kreće od praznog teksta. Ranije je ostajala samo posljednja rečenica. `TranscriptAccumulator` sada čuva sve rečenice (testirano redoslijedom rezultata snimljenim na telefonu).
- Prepoznavač piše vrijeme i sate ciframa („od 7:30“, „5 h“); pravila to sada čitaju.
- U simulatoru prepoznavanje „na uređaju“ za hr-HR prijavljuje podršku, ali se ne pokrene („Failed to initialize recognizer“); testirati na telefonu.
- Nazivi lijekova se loše prepoznaju (sintetički snimak: „sumatriptan“ → „suma“). Dodate su kontekstne riječi (`contextualStrings`: lijekovi iz rječnika, „aura“, „šestica“ …); na tom snimku nisu pomogle, za pravi glas nije izmjereno.
- Pravila zato dopunjuju skraćen naziv lijeka kad dolazi odmah poslije „uzela/popila sam“ i kad je jedinstven početak naziva iz rječnika od najmanje 4 slova („uzela sam suma“ → sumatriptan, „popio sam riza“ → rizatriptan). Bez takvog glagola ništa se ne dopunjuje (npr. „šumu“).
- iOS 26 `SpeechAnalyzer`: `DictationTranscriber` podržava `hr_HR`, `SpeechTranscriber` ne. Isproban na iPhoneu 14 istim snimkom: tekst je isti kao sa `SFSpeechRecognizer` („od 7:30“, „suma“), za isto vrijeme (~15,8 s za 15,7 s zvuka). Prednost mu je samo to što sam javlja kraj rečenice, a traži preuzimanje modela (na telefonu je preuzet tokom testa), pa zamjena trenutno ništa ne poboljšava i nije urađena.

## Šta ne radi u simulatoru (radi rezervno rješenje)

- **HealthKit:** nema podataka u simulatoru; Home pokazuje „—“ za san kad je demo datum isključen. Na telefonu traži dozvolu i čita san, puls u mirovanju i korake.
- **Mikrofon/govor:** zavisi od Mac mikrofona i dozvola; ako nisu dostupni, unos prelazi na kucanje. Za snimke ekrana postoji `-mockSpeech YES`.
- **Avionski režim** nije moguće uključiti u simulatoru; aplikacija ne koristi mrežu osim Open-Meteo, a bez mreže pritisak ostaje iz demo/keširanih podataka.

## Provjereno ručno u simulatoru

- Hladan start sa demo podacima → Home kao na `home.png`.
- Napad sada → demo rečenica → Provjeri zapis (Migrena sa aurom · 07:30 · Sumatriptan, „Vidna aura, lijevo oko“, „Malo sna (5 h)“) → Dodaj intenzitet → Sačuvaj → zapis na Home ekranu.
- „Danas bez napada, sve ok.“ → „Nisam prepoznao napad“ sa „Ponovo“ / „Ručni unos“.
- Odbijene dozvole (govor, notifikacije, lokacija): bez pada, rezervna rješenja rade.
- Izvještaj → PDF (jedna A4 stranica, č ć š ž đ ispravni) → share sheet; QR sa sažetkom.
- Demo datum isključen → pravi datum, pritisak uživo sa Open-Meteo (Podgorica kad lokacija nije dozvoljena).

## Nije urađeno (po „Cut list“ iz `docs/06-build-plan.md`)

1. Onboarding ekrani (dozvole se traže pri prvoj upotrebi).
2. Epilepsija kao poseban režim (tip „Epileptični napad“ i banner za napad duži od 5 minuta postoje).
3. Link za preuzimanje: repozitorijum je javan (https://github.com/r1spekt1/NeuroDnevnik). Simulator build je u Releaseu v1.0 (https://github.com/r1spekt1/NeuroDnevnik/releases/tag/v1.0). Ostaje demo video (vidi `NEXT_STEPS.md` van repozitorijuma).
