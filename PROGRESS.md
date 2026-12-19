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
**MVP abgeschlossen** (v0.8.3, ehemals M1–M6). Ab jetzt **issue-basiert** (Spec.md §16): jede Änderung ist ein GitHub-Issue, ein Issue pro Agent-Session.

**Issue #2 — Verbindungstests AI + iCloud: done**, released as `v0.9.0` (build 15). Settings: Button „Verbindung testen“ pro KI-Provider (Mistral/OpenAI, `GET /v1/models` mit Bearer-Key aus der Keychain) und in der iCloud-Section (PROPFIND Depth:0 auf den principal von contacts.icloud.com, CardDAV-Discovery wiederverwendet); Statusindikator grün/rot mit Kurzursache (Key ungültig / Dienst nicht erreichbar / Quota erschöpft / Serverfehler). Mapping als eigene Einheit `ConnectionStatus` + `ConnectionStatusTests`; HTTP selbst ungetestet. Owner-Test: Release v0.9.0 laden, Settings → „Verbindung testen“ klicken, grün/rot + Ursache prüfen.

**Issue #6 — Automatische Updates via Sparkle 2: done**, released as `v0.10.0` (build 16). Sparkle 2 via SPM (`from: "2.6.4"`) eingebettet+signiert (Contents/Frameworks, Runpath `@executable_path/../Frameworks`); `SUFeedURL` + `SUPublicEDKey` in der App-Info.plist (echte `Info.plist`-Datei, da Xcode 27 unbekannte `INFOPLIST_KEY_*`-Keys nicht mehr injiziert); Settings-Section „Updates“ direkt an den echten `SPUUpdater` gebunden (autom. suchen + autom. installieren, Default AN, plus „Jetzt nach Updates suchen“); signierte `appcast.xml` auf main committed + als Release-Asset an v0.10.0 gehängt. Privater EdDSA-Key nur lokal: `~/SparkleKeys/signature2contact_private.pem` (chmod 600) + Keychain (`Sparkle.Signature2Contact`/`privateKey`) — nie im Repo (Secret-Scan clean, `.gitignore` defensiv um `*.pem`/`SparkleKeys/` ergänzt). README dokumentiert Key-Ablage + Backup-Pflicht. Tests: `SparkleConfigTests` (SUFeedURL/SUPublicEDKey im App-Bundle, Sparkle.framework eingebettet, keine .pem im Bundle). Owner-Test: v0.10.0 installieren, dann nächstes Release — die App meldet das Update automatisch (Sparkle-Dialog), Settings → Updates Toggles prüfen.

**Issue #7 — iCloud „nicht erreichbar“ trotz Netzwerk: `NSURLError -1012`: done**, released as `v0.10.1` (build 17) + **Root-Cause-Korrektur in v0.11.1 (build 19)**. Korrekte Ursache (lokal verifiziert; Owner: kein Proxy, nur Pi-hole-DNS): **-1012 ist `NSURLErrorUserCancelledAuthentication`, kein Zertifikatsfehler** — contacts.icloud.com antwortet auf Basic Auth mit HTTP 401 + `WWW-Authenticate: Basic realm="Newcastle"` (Apple-ID nicht iCloud-fähig — z. B. @posteo.com — oder app-spezifisches Passwort falsch) und URLSession meldet dafür -1012 statt der 401. SecTrust wertet die Apple-Zertifikatskette lokal als gültig aus, `curl` sieht eine normale 401, DNS über Pi-hole liefert dieselben Apple-IPs wie 1.1.1.1 (Pi-hole unkritisch). Fix: `URLErrorCause` in `Network/ConnectionStatus.swift` mappte -1012 fälschlich auf Zertifikat (v0.10.1) — jetzt **-1012 → `.invalidCredentials` („Zugangsdaten falsch (401)“**, Apple-ID muss iCloud-fähig sein), echte Zertifikatsfehler **-1200/-1201/-1202/-1203/-1204 → `.certificateUntrusted`** („Server-Zertifikat nicht vertraut — Root-CA im System-Keychain, Systemzeit prüfen“), -1001 → `.timeout`, -1009 → `.unreachable`; der innere URLError aus `CardDAVError.network`/`AIError.network` wird ausgepackt; gleiches Mapping in Verlauf/Statuszeile; CardDAV-Request/Response-Logging per NSLog (nie den Authorization-Header). Tests: `ConnectionStatusTests` + `CardDAVTests`, `xcodebuild test` (Release) grün. Owner-Test: v0.11.1 laden → Settings → iCloud → „Verbindung testen“ mit **iCloud-fähiger Apple-ID** (@icloud.com) + app-spezifischem Passwort → grün „Verbunden“; mit nicht iCloud-fähiger ID → „Zugangsdaten falsch (401)“ statt „nicht erreichbar“.

**Issue #8 — Versionsanzeige (Titelleiste + Settings/Updates): done**, released as `v0.11.0` (build 18). Titelleiste des Hauptfensters und des Settings-Fensters zeigen die Version aus der Info.plist („Signature2Contact 0.11.0 (18)“, `AppInfo.windowTitle`); Settings → Updates zeigt „Aktuelle Version“ und „Neue Version“ (neuestes `<item>` des signierten Appcasts via `SUFeedURL`, `AppcastParser`/`UpdateFeed`, als „Update verfügbar"/„aktuell" markiert, Reload bei „Jetzt nach Updates suchen“). Neu: `Signature2Contact/Updates/UpdateInfo.swift`. Tests: `SparkleConfigTests` erweitert (AppInfo, compareVersions, AppcastParser-Fixture), `xcodebuild test` (Release) grün. Owner-Test: Release v0.11.0 laden — Titelleiste zeigt v0.11.0 (18), Settings → Updates zeigt aktuelle + neue Version.

**Issue #9 — Hinweistext bei iCloud „Zugangsdaten falsch“: done**, released as `v0.11.2` (build 20). iCloud-Indikator zeigt jetzt „Zugangsdaten falsch (401) — iCloud-fähige Apple-ID + app-spezifisches Passwort (appleid.apple.com) nötig“ (AI bleibt „API-Key ungültig“). Hintergrund: contacts.icloud.com akzeptiert nur iCloud-fähige Apple-IDs + app-spezifische Passwörter (2FA an) — normale gmail/posteo-Apple-ID oder Hauptpasswort → 401 → -1012. Test angepasst, `xcodebuild test` (Release) grün. Owner-Test: v0.11.2 laden, Settings → iCloud → „Verbindung testen“ mit iCloud-fähiger Apple-ID + app-spezifischem Passwort → grün „Verbunden“.

**Next issue:** #4 (Live-Verarbeitungslog) — oder Wahl des Owners. Backlog: #3 Mail-Klassifikation, #1 Modell-Auswahl, #5 Provider über Konfiguration (fertige englische Texte in `docs/issues/`). Weitere Ideen: .eml-Input, Microsoft Graph API. Offen: #7 (Owner verifiziert v0.11.1/v0.11.2 mit iCloud-fähiger Apple-ID; -1012 = 401/Zugangsdaten, siehe oben), #8 (Owner verifiziert v0.11.0: Versionsanzeige Titelleiste + Updates).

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
