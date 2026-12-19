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
M5 — Duplikat-Erkennung + Merge-UI mit Approve/Deny pro Feld: **done**, released as `v0.7.0` — Modul `Merge` (`ContactMerger`: Feldvergleich bestehend vs. neu, Default „Feld übernehmen, wenn im bestehenden leer" (Spec §9), gemergter Contact behält id/uid des bestehenden; `MergeView`: Sheet zweispaltig „In iCloud" vs. „Neu", pro Feld Toggle, „Übernehmen & speichern" / „Abbrechen"). `CardDAVClient`: `resolveUploadTarget` (Duplikat liefert bestehende vCard inkl. href + etag via `ExistingContact`/`DuplicateMatch`), `createNew` (PUT `<uuid>.vcf`) und `updateExisting(href:etag:contact:)` (PUT auf bestehende href mit `If-Match: <etag>`). ContentView: „In iCloud speichern" → Duplikat? Merge-Sheet : direkt PUT. Tests: `MergeTests` + If-Match/Duplikat-Fixtures in `CardDAVTests`. Außerdem Fix: Equatable von Phone/Email/Contact vergleicht fachliche Inhalte (ohne UUIDs) — `VCardTests.testRoundTripPreservesCoreFields` wieder grün.

M6 — Feinschliff: **done**, released as `v0.8.0` — Retry für KI-Clients und CardDAV (Netzwerkfehler + HTTP 429/5xx, max. 2 Wiederholungen, Backoff 1s/2s, nicht bei 4xx; Modul `Network/Retry`, injizierbarer Sleep für Tests), zentrale deutsche Fehlermeldungen (`ErrorMessages.describe`) mit Status + Alert in ContentView (401/403/429-spezifisch in `AIError`/`CardDAVError`), Export-Historie (Modul `History/ExportHistory`, UserDefaults, Cap 20, neueste zuerst; „Verlauf“-DisclosureGroup im Hauptfenster, Eintrag nach jedem .vcf-Export und iCloud-Upload), Komfort („Kontakt verwerfen“, Signaturfeld nach erfolgreichem Upload leeren). Tests: `RetryTests` + `ExportHistoryTests` — `xcodebuild test` (Release) grün (65 Tests).

## Next
**MVP abgeschlossen** (M1–M6, released als `v0.8.0`). Post-MVP-Backlog ist issue-getrieben (Owner-Feature-Liste 2026-12-18): M7 Verbindungstests, M8 Mail-Klassifikation, M9 Live-Verarbeitungslog, M10 Modell-Auswahl, Provider-über-Konfiguration. Fertige Issue-Texte in `docs/issues/` — GitHub-App kann auf das private Repo keine Issues anlegen (404), bitte manuell auf GitHub anlegen (Labels `enhancement`, `post-mvp`) und Nummern in Spec §11 nachtragen. Feature 4 (agnostisches Output-Format) ist bereits seit M2/M2b umgesetzt.
Außerdem offen (Spec §3): .eml-Verarbeitung statt reinem Copy & Paste, Microsoft Graph API statt manuellem .vcf-Import.

## Known issues
- ~~`VCardTests.testRoundTripPreservesCoreFields` red since v0.5.0~~ **fixed in v0.7.0**:
  Equatable of Phone/Email/Contact now compares fachliche Inhalte only (no id/createdAt/
  updatedAt/sourceSignature), so a vCard roundtrip that re-assigns UUIDs still compares equal.
- ~~CI test step (build.yml) red on main since v0.2.1~~ **fixed in v0.4.1**: the app
  target's Release config now sets `ENABLE_TESTABILITY = YES`, so
  `@testable import Signature2Contact` works in Release; the Mistral fixture in
  `AIParserTests` got `id` fields for phones/emails (synthesized Codable does not
  apply default values when decoding). `xcodebuild test` (Release) is green.
- ~~Mistral "KI-Antwort ist kein gültiges JSON"~~ **fixed in v0.8.2 + v0.8.3**: Mistral
  antwortet mit `content` als Block-Array (thinking + text) — wird dekodiert (v0.8.2);
  `id`/`createdAt`/`updatedAt` sind beim Codable-Decoding optional via
  `decodeIfPresent` (v0.8.3), sonst `keyNotFound: id` in `phones[0]`. Lokal verifiziert
  mit der echten Server-Antwort + `xcodebuild test` grün.
- ~~Mistral `AIError.invalidResponse` bei „Signatur parsen" (HTTP 200, aber
  `JSONDecoder.decode(MistralResponse)` schlug fehl)~~ **fixed in v0.8.2**: instrumentiert in
  v0.8.1 (roher Response-Body per NSLog geloggt, gekürzt in der Fehlermeldung; der Owner-Test
  mit v0.8.1 zeigte den echten Server-Body). Ursache: `mistral-large-latest` liefert
  `message.content` bei `response_format json_schema` als **Array von Content-Blöcken**
  (`[{"type":"thinking","thinking":[...]},{"type":"text","text":"{...}"}]`, usage mit
  `reasoning_tokens > 0`), nicht als String. v0.8.2 dekodiert zentral in `AIParser`
  (`ContentValue`: String ODER Block-Array ODER null; `ChatMessage`; Helfer
  `contactJSONString(from:)`/`parsedContact(from:)`), beide Clients (Mistral + OpenAI) nutzen
  `AIParser.parsedContact(from:)`. Tests: echte Block-Array-Fixture in `AIParserTests`.
