# Signature2Contact — Progress

Source of truth for the product: [Spec.md](Spec.md). Changes: [CHANGELOG.md](CHANGELOG.md).

## Current milestone
M1 — Projektgerüst: **done**, released as `v0.2.1`: Xcode project, workspace-only main window, Settings scene (Cmd+, / „Einstellungen …"), Keychain for API keys, unit test target (XCTest), CI build+test on every push, release workflow (tag `v*.*.*` → zip with app + `Install-Update.command` + README as GitHub release asset).
M1b — UI-Split: **done**, released as `v0.2.0`.

## Current milestone
M2 — KI-Parsing: **done**, released as `v0.3.0` — Mistral-Client mit JSON-Schema, Signatur → Contact, editierbare Vorschau in der UI.
M2b — OpenAI-Client: **done**, released as `v0.4.0` — OpenAIClient an gleicher AIParser-Schnittstelle (`gpt-4o-mini`, gleiches contactSchema), Keychain-Account `apiKey.OpenAI`.
M2c — CI test step fix: **done**, released as `v0.4.1` — `ENABLE_TESTABILITY = YES` jetzt auch in der Release-Config des App-Targets, Mistral-Fixture in `AIParserTests` mit `id`-Feldern für phones/emails ergänzt.
M3 — vCard-Encoder + .vcf-Export: **done**, released as `v0.5.0` — Modul `VCard` (`VCardEncoder` vCard 4.0/CRLF/Escaping, `VCardDecoder` für Roundtrips, `VCardFileWriter` via NSSavePanel als `<Nachname>_<Vorname>.vcf`), Button „Als .vcf exportieren" im Hauptfenster, Roundtrip-/Escaping-/CRLF-Tests.
M4 — CardDAV-Client + iCloud-Upload: **done**, released as `v0.6.0` — Modul `CardDAV` (`CardDAVClient`: well-known → principal → home-set → addressbook → PROPFIND Depth:1 bestehende Kontakte → PUT `<uuid>.vcf`, Basic Auth mit Apple-ID + app-spezifischem Passwort aus der Keychain, Accounts `icloud.appleId` / `icloud.appPassword`; `CardDAVMultistatusParser` via XMLParser; `DuplicateMatcher` E-Mail/Tel/Name+Firma — bei Duplikat kein Upload, Hinweis „Kontakt existiert bereits in iCloud“), Settings-Section „iCloud“, Button „In iCloud speichern" im Hauptfenster, `CardDAVTests` (XML-Fixtures, Matching, Request-Building; HTTP selbst ungetestet).

## Next
M5 — Duplikat-Merge-UI mit Approve/Deny pro Feld (Spec §9; Duplikat-Erkennung existiert bereits in `DuplicateMatcher`, Merge-Vorschau zweispaltig, dann PUT mit If-Match für Updates).

## Known issues
- ~~CI test step (build.yml) red on main since v0.2.1~~ **fixed in v0.4.1**: the app
  target's Release config now sets `ENABLE_TESTABILITY = YES`, so
  `@testable import Signature2Contact` works in Release; the Mistral fixture in
  `AIParserTests` got `id` fields for phones/emails (synthesized Codable does not
  apply default values when decoding). `xcodebuild test` (Release) is green.
