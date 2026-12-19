# Signature2Contact — Spezifikation

## 1. Problemstellung
- Dienstliche Telefonate laufen über ein privates iPhone (Dual-SIM). Die Kontakte-App auf dem Arbeits-Mac ist **nicht** mit iCloud verbunden.
- E-Mail-Signaturen enthalten alle nötigen Kontaktdaten, liegen aber als unstrukturierter Text vor.

## 2. Ziele
1. Signaturtext per Copy & Paste in die App eingeben → KI parst in einen strukturierten Kontakt (eigener API-Key des Nutzers; zuerst **Mistral**, später OpenAI).
2. Export des Kontakts:
   - **direkt in iCloud** via CardDAV (contacts.icloud.com, Apple-ID + app-spezifisches Passwort)
   - als **vCard 4.0 (.vcf)** für manuellen Import in Outlook / Microsoft

## 3. Nicht-Ziele (MVP)
- Kein eigener Server, keine Web-App
- Kein Microsoft Graph API (Outlook-Import manuell via .vcf)
- Keine .eml-Verarbeitung (nur reiner Signaturtext; perspektivisch erweiterbar)

## 4. Tech-Stack
- Native macOS-App: **Swift + SwiftUI**, Xcode-Projekt, Ziel macOS 14+
- KI: Mistral API (Default) und OpenAI API, JSON-Schema / Structured Output, API-Key des Nutzers
- Netzwerk: URLSession, HTTPS only
- iCloud: CardDAV gegen contacts.icloud.com (Basic Auth), XMLParser für Antworten
- Secrets: macOS Keychain (kSecClassGenericPassword)
- Kontaktformat: vCard 4.0 (RFC 6350)

## 5. Architektur / Module
- **App**: SwiftUI — Hauptfenster nur Arbeitsbereich (Signatur → Parsing → Kontakt-Vorschau → Export). Einstellungen (KI-Provider, API-Key via Keychain) in eigener `Settings`-Scene (Cmd+, oder Button „Einstellungen …" im Hauptfenster)
- **Models**: Contact, Phone, Email, Address, VCard (Codable)
- **AIParser**: MistralClient, OpenAIClient, AppSettings (gewählter Provider in UserDefaults)
- **Settings**: SettingsView (Provider-Picker, API-Key-Verwaltung via Keychain)
- **VCard**: Encoder/Decoder vCard 4.0
- **CardDAV**: Discovery → Principal → Addressbook → GET/PUT
- **Keychain**: Speicherung von API-Keys und iCloud-Credentials
- **Merge**: Duplikat-Erkennung + Feldvergleich

## 6. Datenmodell Contact
- id (UUID), vorname, nachname, firma, position
- telefonen: [{ typ: mobil/fest/other, nummer }]
- emails: [{ typ: arbeit/privat, adresse }]
- adresse: { strasse, plz, ort, land }
- website, notiz
- quelle (Rohtext der Signatur), erstelltAm, geaendertAm

## 7. KI-Parsing
- Provider wählbar, Default Mistral (z. B. mistral-large-latest)
- System-Prompt + JSON-Schema (strukturierte Ausgabe); Signatur als User-Input
- Antwort gegen Schema validieren, Retry bei Fehlern
- API-Key wird nie geloggt, nur Keychain

## 8. CardDAV-Flow (iCloud)
1. GET https://contacts.icloud.com/.well-known/carddav → principal-URL
2. PROPFIND principal → addressbook-home-set
3. PROPFIND home-set → Addressbook-URL
4. REPORT addressbook-query / PROPFIND Depth:1 → bestehende Kontakte
5. Duplikat-Matching: E-Mail exakt OR Telefonnummer OR (Name + Firma)
6. Bei Duplikat: Merge-Vorschau (Approve/Deny pro Feld), dann PUT mit If-Match (Update) bzw. PUT neue UUID.vcf (neu)
- Auth: Basic, Apple-ID + app-spezifisches Passwort

## 9. Merge-UI (Duplikate)
- Zweispaltig: bestehender Kontakt vs. neuer Kontakt
- Pro Feld Approve/Deny (Toggle); Default: Feld übernehmen, wenn im bestehenden Kontakt leer
- Ergebnis als vCard, dann Upload

## 10. Sicherheit
- API-Keys und iCloud-Passwort ausschließlich in der Keychain
- Kein Klartext in Logs/Config
- App-spezifisches Passwort statt Apple-Hauptpasswort
- Nur HTTPS

## 11. MVP-Roadmap
1. Xcode-Gerüst + UI + Settings-Scene + Keychain + Test-Target (XCTest) + CI (build+test auf jedem Push) + Release-Workflow — **done** (v0.2.1)
2. KI-Parsing mit Mistral und OpenAI (JSON-Schema, `response_format: json_schema`, Modelle `mistral-large-latest` / `gpt-4o-mini`, gleicher System-Prompt und gleiches contactSchema zentral in `AIParser`) → editierbare Kontakt-Vorschau — **done** (Mistral v0.3.0, OpenAI v0.4.0)
   - CI-Testschritt (`xcodebuild test`, Release) seit **v0.4.1 grün**: `ENABLE_TESTABILITY = YES` auch in der Release-Config des App-Targets.
3. vCard-Encoder + .vcf-Export — **done** (v0.5.0)
4. CardDAV-Client + iCloud-Upload — **done** (v0.6.0)
5. Duplikat-Erkennung + Merge-UI mit Approve/Deny pro Feld — **done** (v0.7.0): `DuplicateMatcher` liefert bei Duplikat die bestehende vCard inkl. href + etag (`DuplicateMatch`), `MergeView` zeigt zweispaltig „In iCloud" vs. „Neu" mit Approve/Deny pro Feld (Default: Feld übernehmen, wenn im bestehenden Kontakt leer), danach PUT mit `If-Match: <etag>` auf die bestehende vCard (`CardDAVClient.updateExisting`); ohne Duplikat PUT `<uuid>.vcf` wie bisher (Duplikat-Erkennung ohne Merge bereits in v0.6.0: `DuplicateMatcher` prüfte vor dem Upload, bei Duplikat kein Upload sondern Hinweis „Kontakt existiert bereits in iCloud")
6. Feinschliff: Fehlerbehandlung, Retry, Export-Historie — **done** (v0.8.0). **Damit ist der MVP abgeschlossen (alle Punkte 1–6 erledigt).**
   - Fußnote (v0.8.1, Troubleshooting der KI-Clients): Die rohe HTTP-Antwort wird per NSLog geloggt (nur der Response-Body, nie der API-Key — siehe §7/§10), und `AIError.invalidResponse`/`emptyResponse` nehmen den Roh-Body gekürzt (~800 Zeichen) in die Fehlermeldung auf. Beim Decoding ist `message.content` optional; fehlt/null, wird das Structured-Outputs-Feld `message.parsed` als Fallback dekodiert, fehlt beides → `AIError.invalidJSON` mit Roh-Body. Debug-Skript für den echten Request: `tools/mistral-debug.sh`.
   - Fußnote (v0.8.2, löst das v0.8.1-Known-Issue): `mistral-large-latest` liefert `message.content`
     bei `response_format json_schema` als **Array von Content-Blöcken** (thinking + text), nicht als
     String. Zentral in `AIParser` dekodiert: `ContentValue` (String ODER Block-Array ODER null) in
     `ChatMessage`; beide Clients nutzen `AIParser.parsedContact(from:)` — der erste `text`-Block
     ist das JSON, thinking-Blöcke werden ignoriert.

### Post-MVP Backlog (issue-getrieben)
Feature-Liste des Owners vom 2026-12-18. Fertige Issue-Texte liegen in `docs/issues/` — die GitHub-App hat keinen API-Zugriff auf das private Repo (404), Issues bitte manuell auf GitHub anlegen und die Nummern hier nachtragen.

- **M7 — Verbindungstests** (Features 1+2) → `docs/issues/m7-verbindungstests-ai-icloud.md`: AI-Token-Test per einfachem API-Call (`GET /v1/models`) + iCloud-Auth-Test (PROPFIND principal), Statusindikator grün/rot in den Einstellungen mit Kurzursache (Token ungültig / Dienst unerreichbar / Quota erschöpft)
- **M8 — Automatische Mail-Klassifikation** (Feature 3) → `docs/issues/m8-mail-klassifikation.md`: lokale Domain-Regeln (Freemail-Liste → privat, Firmen-Domain → geschäftlich), AI-Fallback nur bei unbekannten Domains
- **M9 — Live-Verarbeitungslog** (Feature 5) → `docs/issues/m9-live-verarbeitungslog.md`: Schritt-für-Schritt-Log während Parse/Upload im Hauptfenster
- **M10 — Konfigurierbare Modell-Auswahl** (Feature 6) → `docs/issues/m10-modell-auswahl.md`: Modell-Liste dynamisch via API (`GET /v1/models`) auf Knopfdruck ermitteln, persistent speichern, Empfehlung für Signatur-Anwendungsfall
- **Provider über Konfiguration** (Rest von Feature 4) → `docs/issues/provider-konfiguration.md`

**Feature 4 (agnostisches Signatur-Output-Format) ist bereits seit M2/M2b umgesetzt:** zentrales JSON-Schema + System-Prompt in `AIParser`, strukturell identische Antworten aller angebundenen Dienste (Mistral, OpenAI), keine dienstspezifische Datenaufbereitung in der App.

## 12. Festgelegte Entscheidungen
- App-Name: Signature2Contact
- Repo: github.com/reneschiller/Signature2Contact (privat)
- Erster KI-Provider: Mistral, dann OpenAI
- Eingabe: Copy & Paste (reiner Text)
- iCloud: direkter CardDAV-Upload aus der App
- Microsoft/Outlook: manueller Import via .vcf
- Duplikate: Merge mit Approve/Deny pro Feld

## 13. Tests
- Unit: vCard Encode/Decode, Schema-Validierung, Merge-Logik, CardDAV-XML-Parsing
- Manuell: echte Signaturen (deutsch/englisch), iCloud-Upload, Outlook-Import

## 14. Builds & Releases (Workflow wie im MacOStranslator-Projekt)
- CI: `.github/workflows/build.yml` baut bei jedem Push/PR auf `main` mit `xcodebuild` (Release) auf einem `macos-15`-Runner.
- Release: semver-Tag `v*.*.*` pushen (Tag muss zu `MARKETING_VERSION` im Xcode-Projekt passen). `.github/workflows/release.yml` baut die App auf `macos-15` und erstellt automatisch ein GitHub-Release mit einem Zip als Asset. **Zip-Inhalt: `Signature2Contact.app`, `Install-Update.command`, `README.md`** (flach, wie im MacOStranslator-Projekt).
- `Install-Update.command` (Repo-Root, exec bit gesetzt): Doppelklick nach dem Entpacken — entfernt die Quarantine, installiert nach `/Applications`, startet die App. README verweist als STEP 1 auf das Skript, nicht auf die App direkt.
- Versionierung: MAJOR.MINOR.PATCH (PATCH Bugfix, MINOR Feature, MAJOR Breaking); jeder Release-Eintrag in `CHANGELOG.md`.
- Doku im Repo-Root: `Spec.md` (dieses Dokument), `PROGRESS.md` (aktueller Stand, nächster Schritt, offene Punkte — nach jedem Meilenstein aktualisieren), `CHANGELOG.md`, `README.md` (nicht-technische Installationsanleitung, Releases verlinkt).
- Der Owner testet immer die fertige App aus dem Release-Zip, nie einen Debug-Build.
