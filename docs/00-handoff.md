# Neuro Dnevnik — handoff za Claude Code

> Originalni README iz handoffa (putanje su relativne u odnosu na root repozitorijuma). Aktuelni opis projekta je u [`README.md`](../README.md).

Sve što imamo o projektu, spremno da Claude Code noćas napravi iOS aplikaciju (SwiftUI). Demo je u 13:30.

## Šta je unutra

| Fajl | Šta sadrži |
| --- | --- |
| `CLAUDE.md` | Glavna uputstva za Claude Code: stek, pravila, definicija gotovog. Claude Code ga čita sam. |
| `docs/01-product.md` | Koncept, problem, korisnici, obim MVP-a, funkcionalni i nefunkcionalni zahtjevi |
| `docs/02-data.md` | Izvori podataka i učestalost, SwiftData modeli, JSON šema za ekstrakciju, prompt, pravila za rezervni sistem, demo podaci |
| `docs/03-architecture.md` | Arhitektura, Apple frameworci, struktura projekta, navigacija, privatnost, Info.plist tekstovi |
| `docs/04-insights.md` | Kako se računaju uvidi, boje kalendara, brojevi u izvještaju |
| `docs/05-design.md` | Brending, boje, fontovi, komponente i specifikacija svakog ekrana |
| `docs/06-build-plan.md` | Plan noći po satima, šta prvo izbaciti, rizici, scenario za demo, checklista |
| `design/mockups.html` | Izvorni dizajn svih 6 ekrana (tačan CSS) |
| `design/screens/*.png` | Ekrani kao slike (+ `_overview.png`) |
| `design/Theme.swift` | Boje, fontovi i osnovne komponente za SwiftUI |
| `design/fonts/` | Anton i Archivo (SIL OFL licenca, smiju se ugraditi u aplikaciju) |
| `data/demo_seed.json` | Demo podaci (Ana, 14 napada, 93 dana konteksta) koji daju tačno brojeve sa ekrana |
| `data/medications_me.json` | Rječnik lijekova za prepoznavanje |
| `data/test_utterances.json` | 15 rečenica sa tačnim očekivanim zapisom, za testove |

## Kako početi

1. Raspakuj folder i otvori ga u terminalu (ovo postaje root repozitorijuma, ili ga kopiraj u prazan folder projekta).
2. `git init && git add . && git commit -m "Handoff"`
3. Pokreni `claude` u tom folderu i pošalji:

> Pročitaj CLAUDE.md i sve u docs/ redom koji CLAUDE.md navodi. Zatim napravi Xcode projekat NeuroDnevnik i radi po docs/06-build-plan.md, milestone po milestone. Poslije svakog milestone-a pokreni build, uporedi ekran sa design/screens/*.png i napravi commit. Ako nešto Apple-specifično ne radi u simulatoru, nastavi sa rezervnim rješenjem i zapiši to u NOTES.md.

## Odluke koje su već donesene

- iOS 26, SwiftUI, SwiftData, bez dodatnih biblioteka.
- Govor u tekst: Apple Speech sa hrvatskim (`hr-HR`), jer srpski nije podržan.
- Ekstrakcija: Apple Foundation Models na uređaju, uz rezervni sistem pravila koji uvijek radi. Na iPhoneu 14 radiće samo pravila (model traži iPhone 15 Pro ili noviji).
- Uvidi: obična statistika, ne AI.
- Demo datum: nedjelja, 15. novembar 2026, kao na ekranima.

## Na šta paziti

- Kurs daje 0 poena ako link za preuzimanje aplikacije ne radi. Odluči do ujutru da li je to TestFlight (traži plaćen Apple Developer nalog) ili GitHub repo uz build i video.
- Brojevi u kalendaru za novembar iz demo podataka daju 5,7, a na slici piše 5,8. Aplikacija treba da prikaže izračunatu vrijednost.
