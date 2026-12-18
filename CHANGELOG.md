# Changelog

All notable changes to Signature2Contact are documented here.
Versions follow semantic versioning (`MAJOR.MINOR.PATCH`): PATCH for bugfixes,
MINOR for new features, MAJOR for breaking changes. The GitHub release tag
always matches the app version (e.g. `v0.1.0`).

## [0.5.0] — 2026-12-18

### Added
- M3: vCard-Encoder + .vcf-Export. Neues Modul `VCard` im App-Target:
  `VCardEncoder` (Contact → vCard 4.0 nach RFC 6350: BEGIN/VERSION:4.0/FN/N/ORG/
  TITLE/TEL/EMAIL/ADR/URL/NOTE/UID/REV, CRLF-Zeilenenden, Escaping von `\`, `;`,
  `,` und Newlines in Werten), `VCardDecoder` (einfacher Parser vCard → Contact,
  inkl. Unfolding und Unescaping — für Roundtrip-Tests und später M5
  Duplikat-Merging), `VCardFileWriter` (speichert via NSSavePanel als .vcf,
  Dateiname `<Nachname>_<Vorname>.vcf`).
- Button „Als .vcf exportieren" im Hauptfenster, aktiv sobald ein Kontakt geparst
  ist (`hasContact`); der Speicherpfad wird im Status angezeigt.
- Unit tests (`VCardTests`): Roundtrip Contact → vCard → Contact (Kernfelder),
  Escaping-Test (Komma/Semikolon/Newline im Firmennamen), VERSION:4.0- und
  CRLF-Prüfung im Output, Dateiname des Exports.
- App version 0.5.0 (build 8).

## [0.4.1] — 2026-12-18

### Fixed
- CI test step (`xcodebuild test`, Release, in `.github/workflows/build.yml`) is
  green again: `ENABLE_TESTABILITY = YES` is now also set in the app target's
  Release configuration (previously only Debug), so
  `@testable import Signature2Contact` no longer fails with "module
  'Signature2Contact' was not compiled for testing".
- Mistral fixture in `AIParserTests` now includes `id` fields (UUID strings) for
  phones/emails — synthesized Codable does not apply default values when
  decoding, so the fixture without `id`s would fail once testability is enabled.
  The OpenAI fixture already had `id`s and is unchanged.
- App version 0.4.1 (build 7).

## [0.4.0] — 2026-12-18

### Added
- M2b: OpenAI-Client angebunden (`api.openai.com`, Chat Completions, Modell
  `gpt-4o-mini`, `response_format: json_schema` mit dem gleichen contactSchema
  wie Mistral). Gleiche `AIParser`-Schnittstelle — der Provider-Switch in den
  Einstellungen funktioniert jetzt für beide Provider; der OpenAI-Key wird in der
  Keychain unter Account `apiKey.OpenAI` gespeichert.
- System-Prompt und contactSchema liegen jetzt zentral in `AIParser` und werden
  von beiden Clients genutzt (MistralClient entsprechend umgestellt).
- Unit tests: OpenAI-Response-Fixture dekodieren + Mapping nach Contact,
  Endpoint/Modell-Assertions für OpenAIClient.
- App version 0.4.0 (build 6).

## [0.3.0] — 2026-12-18

### Added
- M2: KI-Parsing mit Mistral (`api.mistral.ai`, Chat Completions, strukturierte
  JSON-Schema-Antwort). "Signatur parsen" im Hauptfenster liefert einen Contact,
  der in der UI editierbar ist (Felder, Telefon-/E-Mail-Listen mit add/remove).
- `AIParser` mit Provider-Switch (Mistral angebunden, OpenAI meldet
  "noch nicht angebunden"), `ParsedContact`-DTO, Fehler-Enum mit deutschen Meldungen.
- Unit tests: Mistral-Response-Fixture dekodieren + Mapping nach Contact,
  JSON-Schema validieren.
- App version 0.3.0 (build 5).

## [0.2.1] — 2026-12-18

### Added
- Unit test target `Signature2ContactTests` (XCTest): Codable round-trip for the
  Contact model, AppSettings provider round-trip, Keychain save/load/delete.
- CI workflow now also runs `xcodebuild test` (Release) on every push/PR.
- App version 0.2.1 (build 4). M1 (skeleton) is complete.

## [0.2.0] — 2026-12-18

### Changed
- UI split: the main window is now workspace only (signature input, parse button,
  contact preview). Settings (provider picker, API key management via Keychain)
  moved to a separate Settings window (Cmd+, or the "Einstellungen …" button).
- App version 0.2.0 (build 3).

## [0.1.1] — 2026-12-18

### Changed
- Release zip now contains the app plus `Install-Update.command` and `README.md`
  (same install flow as MacOSTranslator): double-click the script to remove the
  quarantine attribute, install to `/Applications` and launch the app.
- App version 0.1.1 (build 2).

## [0.1.0] — 2026-12-18

### Added
- Xcode project skeleton (SwiftUI, macOS 14+): signature text input, provider
  picker (Mistral / OpenAI), API key storage in the macOS Keychain, parse
  button (stub — KI wiring follows in 0.2.0).
- CI workflow (build on push/PR via `xcodebuild`, macos-15 runner) and release
  workflow (push a `v*.*.*` tag → GitHub Actions builds the app and creates a
  GitHub release with the app zip attached).
