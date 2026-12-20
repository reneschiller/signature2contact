# Changelog

All notable changes to Signature2Contact are documented here.
Versions follow semantic versioning (`MAJOR.MINOR.PATCH`): PATCH for bugfixes,
MINOR for new features, MAJOR for breaking changes. The GitHub release tag
always matches the app version (e.g. `v0.1.0`).

## [0.11.3] — 2026-12-19

### Fixed
- Issue #7 (weiter gegen contacts.icloud.com verifiziert, diesmal mit iCloud-fähiger Apple-ID —
  Lokal wurde der komplette Discovery-Flow live getestet):
  - **Discovery repariert**: iCloud beantwortet `GET /.well-known/carddav` mit **400
    "Invalid resource URL"** (daher „Serverfehler 400“ im Verbindungstest). Stattdessen
    liefert `PROPFIND Depth:0` auf die Root `https://contacts.icloud.com/` die
    `current-user-principal` (207). `CardDAVClient.discoverPrincipal()` nutzt jetzt
    `principalRequest()` (PROPFIND Depth:0 auf die Root).
  - **Bestehende Kontakte laden repariert**: iCloud liefert `card:address-data` in
    PROPFIND-Antworten NICHT (propstat 404) — die vCards kommen nur per **GET auf die
    jeweilige .vcf-href**. `fetchExistingContacts` macht jetzt PROPFIND Depth:1 (hrefs +
    etags) und lädt jede vCard per GET; Duplikat-Erkennung funktioniert damit wieder.
    Parser: neues `CardDAVMultistatus.contactResources` (nur .vcf-Ressourcen, Collection
    ausgeschlossen).
- Unit tests: `principalRequest()` (PROPFIND/Depth:0/Root/Authorization), Fixture-Test
  `contactResources` (iCloud-404-propstat-Stil), Logging-Test auf `baseURL` umgestellt.
  `xcodebuild test` (Release) grün.
- App version 0.11.3 (build 21).

### Fixed (build 22 — Re-Release unter dem gleichen Tag v0.11.3, Owner-Regel Spec §13)
- Issue #10 (Bug: Umlaute/Sonderzeichen korrupt beim Export — „Straße“ wurde zu „Stra√üe“,
  weil UTF-8-Bytes als MacRoman gelesen wurden): Alle String↔Data-Konvertierungen auf den
  Exportpfaden sind jetzt explizit und zentral UTF-8 (vCard 4.0 ist UTF-8, RFC 6350 §3.3):
  - `VCardEncoder.encodeData` (`Data(vCard.utf8)`) ist die einzige String→Data-Stelle für
    vCards; beide CardDAV-PUT-Pfade (`newContactRequest`/`createNew`, `updateRequest`/
    `updateExisting`) senden genau diese Bytes mit `Content-Type: text/vcard; charset=utf-8`.
  - Die .vcf-Datei wird als UTF-8 **mit BOM** geschrieben (`VCardFileWriter.write`), damit die
    Datei eindeutig als UTF-8 erkannt wird (ohne BOM kann Software ohne UTF-8-Autoerkennung
    die Bytes als MacRoman lesen); `VCardDecoder` strippt ein führendes BOM (Roundtrip).
  - Unit-Tests (Issue #10): Fixture-Kontakt mit `Straße`, `äöüÄÖÜ`, `€` → vCard-Bytes sind
    valides UTF-8 (ß = `C3 9F`, € = `E2 82 AC`) und round-trippen zurück zum selben String;
    PUT-Body-Bytes == UTF-8-Bytes der vCard + `charset=utf-8`-Header; FileWriter schreibt
    UTF-8+BOM. `xcodebuild test` (Release) grün.
- App version 0.11.3 (build 22).

### Fixed (build 23 — weiterer Re-Release unter dem gleichen Tag v0.11.3, Owner-Feedback)
- Issue #10 Folgebefund (Owner-Screenshot vom iPhone: „MaierstraÃe“ in iCloud): Live-Test gegen
  contacts.icloud.com (echte iCloud-Credentials aus dem lokalen Keychain, Test-vCards wurden
  nach dem Test gelöscht) zeigte: PUT im App-Format (vCard 4.0, UTF-8-Body,
  `Content-Type: text/vcard; charset=utf-8`) wird von iCloud **byte-korrekt gespeichert** und
  als `text/plain; charset=UTF-8` zurückgeliefert — die vCard in iCloud enthielt `Maierstraße 45`
  korrekt (ß = `C3 9F`). Das iPhone liest TEXT-Werte einer vCard ohne `CHARSET`-Parameter aber
  als MacRoman. Fix: `VCardEncoder` hängt an alle TEXT-Werte (FN, N, ORG, TITLE, ADR, NOTE)
  explizit `;CHARSET=UTF-8` — iCloud akzeptiert das bei vCard 4.0 (PUT 201) und speichert die
  Parameter 1:1, das iPhone liest die Werte damit als UTF-8. `.vcf` bleibt UTF-8 **mit BOM**;
  BOM im HTTP-PUT-Body ist kontraproduktiv (iCloud: 403 „VCARD parse error“) und wird deshalb
  nicht gesendet. `VCardDecoder` ignoriert CHARSET-Parameter (Roundtrip-getestet).
  - Unit-Tests: Encoder-Output trägt `;CHARSET=UTF-8` an TEXT-Werten; Decoder liest eine
    iCloud-vCard mit CHARSET-Parametern korrekt; bestehende Byte-/Roundtrip-/Request-Tests
    angepasst. `xcodebuild test` (Release) grün.
- App version 0.11.3 (build 23).

## [0.11.2] — 2026-12-19

### Changed
- Issue #9: iCloud-Statustext bei abgelehnter Anmeldung präzisiert — statt nur „Zugangsdaten falsch"
  jetzt „Zugangsdaten falsch (401) — iCloud-fähige Apple-ID + app-spezifisches Passwort
  (appleid.apple.com) nötig“. Häufige Ursachen für die 401: Apple-ID ohne iCloud (z. B. reine
  gmail/posteo-Adresse als Apple-ID) oder normales Apple-ID-Passwort statt app-spezifischem Passwort.
  KI-Dienst bleibt „API-Key ungültig". Unit-Test angepasst.
- App version 0.11.2 (build 20).

## [0.11.1] — 2026-12-19

### Fixed
- Issue #7 (Korrektur der v0.10.1-Diagnose): `NSURLError -1012` ist **kein** Zertifikatsfehler,
  sondern `NSURLErrorUserCancelledAuthentication` (laut NSURLError.h): contacts.icloud.com antwortet
  auf Basic Auth mit **HTTP 401 + WWW-Authenticate-Challenge** (z. B. Apple-ID nicht iCloud-fähig
  oder app-spezifisches Passwort falsch) — URLSession meldet dann -1012 statt der 401 zurückzugeben.
  Lokal verifiziert: SecTrust wertet die Apple-Zertifikatskette als gültig aus, `curl` sieht eine
  normale 401, DNS über Pi-hole liefert dieselben Apple-IPs wie öffentliches DNS (Pi-hole ist also
  unkritisch). Mapping korrigiert: **-1012 → `.invalidCredentials`** („Zugangsdaten falsch (401)“);
  echte Zertifikatsfehler bleiben **-1200/-1201/-1202/-1203/-1204 → `.certificateUntrusted`**,
  -1001 → `.timeout`, -1009 → `.unreachable`. Gilt für Verbindungstest und Verlaufs-/Fehlertexte.
- Unit tests angepasst/erweitert: -1012 (auch gewrappt in `CardDAVError.network`) → `.invalidCredentials`,
  -1200…-1204 → `.certificateUntrusted`, User-Messages (401 vs. Zertifikat vs. Timeout).
- App version 0.11.1 (build 19).

## [0.11.0] — 2026-12-19

### Added
- Issue #8: Versionsanzeige in der App.
  - **Titelleiste**: Hauptfenster und Settings-Fenster zeigen die Version aus der Info.plist,
    z. B. „Signature2Contact 0.11.0 (18)" (nicht hartkodiert — `AppInfo.windowTitle` liest
    `CFBundleShortVersionString`/`CFBundleVersion`).
  - **Settings → Updates**: zwei Zeilen „Aktuelle Version" (z. B. 0.11.0 (18)) und „Neue Version"
    — die neueste Version wird aus dem signierten Appcast (`SUFeedURL`, erstes `<item>`) gelesen
    und als „Update verfügbar" bzw. „aktuell" markiert; nach „Jetzt nach Updates suchen" wird
    der Appcast erneut geladen.
  - Neu: `Updates/UpdateInfo.swift` mit `AppInfo` (Version/Build/Vergleich `compareVersions`),
    `AppcastParser` (reine XMLParser-Funktion, erstes `<item>` gewinnt) und `UpdateFeed`
    (GET auf den Appcast, Timeout 15 s).
- Unit tests (`SparkleConfigTests`): `AppInfo` liest Version/Build/Feed-URL aus dem App-Bundle,
  `compareVersions` (numerisch pro Komponente), `AppcastParser` mit Fixture (erstes Item gewinnt,
  ungültiges/leeres XML → nil), `isNewerThanCurrent`.
- App version 0.11.0 (build 18).

## [0.10.1] — 2026-12-19

### Fixed
- Issue #7: iCloud-Verbindungstest und -Upload zeigten pauschal „iCloud nicht erreichbar“,
  obwohl der Verlauf `NSURLErrorDomain -1012` (`NSURLErrorServerCertificateUntrusted`) enthielt —
  ein TLS-/Zertifikatsfehler, kein Netzwerkfehler.
  - Neues reines Mapping `URLErrorCause` in `Network/ConnectionStatus.swift`: URLError -1012 sowie
    -1200/-1201/-1202/-1203/-1204 (Zertifikat nicht vertraut / unbekannte Root / falsches Datum)
    → eigener Status `.certificateUntrusted` mit Text „Server-Zertifikat nicht vertraut — evtl.
    Firmennetz/Proxy: Root-CA im System-Keychain installieren (Systemeinstellungen bzw. IT),
    Systemzeit prüfen“; Timeout (-1001) → eigener Status `.timeout` („Zeitüberschreitung — … antwortet
    nicht“); -1009 und andere Netzwerkfehler bleiben `.unreachable` („nicht erreichbar“).
  - `ConnectionStatus.status(for:)` packt den inneren URLError aus `AIError.network` /
    `CardDAVError.network` aus und klassifiziert ihn einzeln (vorher: jeder gewrappte Netzwerkfehler
    war „nicht erreichbar“ — genau der gemeldete Bug).
  - Gleiches Mapping in den Fehlertexten von `CardDAVError.network` und `AIError.network`
    (Verlauf/Statuszeile zeigen jetzt z. B. den Zertifikats-Text statt `NSURLErrorDomain -1012`).
  - CardDAV-Logging per NSLog wie bei den KI-Clients (seit v0.8.1): Request (Methode + URL),
    Response (HTTP-Status, finale URL, Body auf 4000 Zeichen gekürzt) und URLError-Code —
    **niemals der Authorization-Header** (Basic Auth mit Apple-ID + Passwort). Sichtbar in Console.app.
  - Doku: Spec §8 Known Constraints + README Troubleshooting (Root-CA im System-Keychain, Systemzeit prüfen).
- Unit tests (`ConnectionStatusTests`, `CardDAVTests`): Mapping -1012/-1200…-1204 → `.certificateUntrusted`
  (auch gewrappt in `CardDAVError.network`/`AIError.network`), -1001 → `.timeout`, -1009 → `.unreachable`,
  401/403 → `.invalidCredentials`, 429 → `.quotaExhausted`, Kurzursachen-Texte, `URLErrorCause`
  (Detection + User-Messages), Fehlertexte der `.network`-Fälle, Logging-Helfer (ohne Absturz, ohne Auth-Header).
- App version 0.10.1 (build 17).

## [0.10.0] — 2026-12-19

### Added
- Issue #6: Automatische Updates direkt in der App via **Sparkle 2** (Swift Package Manager, `from: "2.6.4"`, 2.x).
  - `Sparkle.framework` wird in die App eingebettet und signiert (Contents/Frameworks, Runpath `@executable_path/../Frameworks`).
  - `SUFeedURL` und `SUPublicEDKey` liegen in der `Info.plist` der App (Feed: `appcast.xml` auf `main` im Repo).
  - Settings: eigene Section „Updates“ — „Automatisch nach Updates suchen“ und „Updates automatisch installieren“
    (beide direkt an den echten `SPUUpdater` gebunden, Default AN) sowie Button „Jetzt nach Updates suchen“. Standard-Sparkle-Dialoge.
  - Release-Prozess: pro Release `appcast.xml` mit `sign_update` + privatem EdDSA-Key signieren, auf `main` committen und als Asset an den GitHub-Release hängen. Der private Key liegt **nur lokal** auf dem Mac des Owners
    (`~/SparkleKeys/signature2contact_private.pem`, chmod 600, **nie im Repo/CI**) und in der macOS-Keychain (`Sparkle.Signature2Contact` / `privateKey`). Backup-Pflicht: Key weg = keine signierten Updates mehr.
  - `Install-Update.command` bleibt der dokumentierte Weg für die Erstinstallation und als manuelle Fallback.
- Unit tests (`SparkleConfigTests`): `SUFeedURL`/`SUPublicEDKey` in der Info.plist des gebauten App-Bundles, Sparkle.framework eingebettet, keine `.pem`-Datei im Bundle.
- App version 0.10.0 (build 16).

## [0.9.0] — 2026-12-19

### Added
- Issue #2: Verbindungstests für KI-Dienst und iCloud in den Einstellungen (Statusindikator grün/rot mit Kurzursache).
  - Settings: Button „Verbindung testen“ pro KI-Provider (Mistral/OpenAI) in einer eigenen Section — Test ist ein
    einfacher `GET /v1/models` mit dem Bearer-Key aus der Keychain (Service `Signature2Contact`, Account `apiKey.<Provider>`).
  - Settings: Button „Verbindung testen“ in der iCloud-Section — Authentifizierungsanfrage via PROPFIND Depth:0 auf den
    principal von contacts.icloud.com (CardDAVClient/Discovery wiederverwendet) mit Apple-ID + app-spezifischem Passwort aus der Keychain.
  - Statusindikator pro Dienst: grüner Punkt + „Verbunden“ bei 2xx (207), roter Punkt + Kurzursache bei Fehler:
    401/403 → „API-Key ungültig“ bzw. „Zugangsdaten falsch“, Netzwerk/Timeout → „Dienst nicht erreichbar“ bzw.
    „iCloud nicht erreichbar“, 429 → „Quota/Rate-Limit erschöpft“, andere 4xx/5xx → „Serverfehler <code>“.
  - Neue Dateien: `Network/ConnectionStatus.swift` (Enum + Mapping `status(forHTTPStatus:)`/`status(for:)` + Kurzursache
    als eigene testbare Einheit), `Network/ConnectionTester.swift` (führt die Tests aus), `Settings/ConnectionStatusIndicator.swift`
    (farbiger Punkt + Text), SettingsView erweitert.
- Unit tests (`ConnectionStatusTests`): Mapping 200/207/401/403/429/400/404/500/502/503 → Status, URLError
  (Netzwerk/Timeout) und gewrappte Client-Fehler → Status, Kurzursache pro Dienst (AI vs. iCloud), `isConnected`,
  Request-Building (URL, GET, Bearer-Header, Timeout). HTTP selbst wird nicht getestet.
- App version 0.9.0 (build 15).

## [0.8.3] — 2026-12-18

### Fixed
- KI-Parsing gegen Mistral korrigiert: `Phone`/`Email`/`Contact` dekodieren `id`
  (und `createdAt`/`updatedAt`) jetzt per `decodeIfPresent` — das JSON der KI
  enthält keine `id`, bisher schlug das Decoding mit `keyNotFound: id` fehl
  („KI-Antwort ist kein gültiges JSON“). Memberwise-Inits explizit ergänzt.
- Lokal verifiziert: Fixture der echten Mistral-Antwort (content als Block-Array mit
  thinking + text) dekodiert zu `ParsedContact`, `xcodebuild test` grün.
- App version 0.8.3 (build 14).

## [0.8.2] — 2026-12-18

### Fixed
- Known Issue aus v0.8.1 gefixt: `mistral-large-latest` antwortet bei `response_format
  json_schema` NICHT mit `content` als String, sondern als **Array von Content-Blöcken**
  (`[{"type":"thinking","thinking":[...]},{"type":"text","text":"{...JSON..."}]`, usage mit
  `reasoning_tokens > 0`) — deshalb schlug das bisherige `content: String`-Decoding fehl
  (`AIError.invalidResponse`). v0.8.2 dekodiert beides:
  - Zentral in `AIParser`: `enum ContentValue: Codable` (`.string(String)` / `.blocks([ContentBlock])`
    / `.null`, eigener `init(from:)` über singleValueContainer + `encode(to:)`), `ContentBlock`
    (`type`/`text`/`thinking`, `ThinkingPart` als Platzhalter zum Decoden) und `ChatMessage`
    (`role`/`content`/`parsed`). Helfer: `AIParser.contactJSONString(from:)` (bei `.string` der
    String, leer → nil; bei `.blocks` der erste Block mit `type == "text"` und `text != nil`,
    thinking-Blöcke werden ignoriert; bei `.null`/nil → nil) und `AIParser.parsedContact(from:)`
    (ParsedContact aus dem JSON-String dekodieren, sonst `message.parsed`).
  - `MistralClient`/`OpenAIClient`: Response-Message-Typ auf `ChatMessage` umgestellt;
    `parseResponse` nutzt `AIParser.parsedContact(from:)` (Reihenfolge: content-String/Blöcke →
    JSON → ParsedContact, sonst `message.parsed`); beides nil → `AIError.invalidJSON` mit Roh-Body,
    content leer → `AIError.emptyResponse`. Roh-Body-Logging per NSLog und Body-Ausschnitt in
    den Fehlermeldungen bleiben (v0.8.1).
- Unit tests (`AIParserTests`): echte Mistral-Rohantwort (content als Block-Array mit thinking-
  + text-Block, gekürzt) → Contact mit firstName "Max" (beide Clients), content als String → ok,
  nur `parsed` (ohne content-Key) → ok, `content: null` + `parsed: null` → `invalidJSON` mit
  Roh-Body, `contactJSONString`-Helper (erster text-Block, thinking ignoriert, leer → nil) und
  `ContentValue`-Decoding (null/String/Block-Array) inkl. Encode-Roundtrip. `xcodebuild test`
  (Release) grün.
- App version 0.8.2 (build 13).

## [0.8.1] — 2026-12-18

### Fixed
- Troubleshooting/Instrumentierung der KI-Clients (Mistral + OpenAI) — behebt das Known Issue
  „Ungültige Antwort vom KI-Server" bei HTTP 200 (Envelope-Decode schlägt fehl, vermutlich
  `message.content: null` oder ein unerwartetes Feld in der Antwort):
  - Roher HTTP-Response-Body wird per `NSLog` geloggt (`AIParser.logRawResponse`) — AUSSCHLIESSLICH
    der Body, nie der API-Key (Spec §7/§10); sichtbar in Console.app.
  - `AIError.invalidResponse` und `AIError.emptyResponse` tragen den rohen Body (auf 800 Zeichen
    gekürzt, `AIParser.excerpt`) in der Fehlermeldung, die der Owner in App/Console sieht.
  - Robusteres Decoding: `message.content` ist jetzt optional; fehlt/null, wird zusätzlich das
    Structured-Outputs-Feld `message.parsed` dekodiert; fehlt beides → `AIError.invalidJSON` mit
    Roh-Body (statt `invalidResponse`). `ParsedContact`-Decode aus `content` wie bisher.
  - Dekodierlogik als reine, netzwerkfreie Funktion `MistralClient.parseResponse(data:sourceSignature:)`
    bzw. `OpenAIClient.parseResponse(...)` extrahiert, damit Fixtures ohne HTTP testbar sind.
- Unit tests (`AIParserTests`): Fixtures mit `content: null` + `parsed`-Feld (beide Clients), kaputter
  Envelope → Fehlermeldung enthält Body-Ausschnitt, Kürzung des Body auf 800 Zeichen,
  `content: null` ohne `parsed` → `invalidJSON` mit Roh-Body, `content: ""` → `emptyResponse` mit
  Roh-Body, `excerpt`-Helper. `xcodebuild test` (Release) grün (72 Tests).
- App version 0.8.1 (build 12).

## [0.8.0] — 2026-12-18

### Added
- M6: Feinschliff — Fehlerbehandlung, Retry, Export-Historie (Spec §11 Punkt 6). **Damit ist der MVP abgeschlossen.**
- Retry: neues Modul `Network` mit zentraler `Retry.perform`-Hilfsfunktion — Netzwerkfehler und
  HTTP 429/5xx werden bis zu 2 Mal wiederholt (Backoff 1s, 2s), 4xx nicht. Eingebaut in
  `MistralClient`/`OpenAIClient` (HTTP-Call + Statusprüfung laufen im Retry-Block) und in alle
  CardDAV-Calls (GET/PROPFIND/PUT über `CardDAVClient.perform(_:)`). `sleep` und `isRetryable`
  sind injizierbar, damit die Logik ohne echte Wartezeit testbar ist.
- Fehlerbehandlung: zentrale deutsche Meldungen (`ErrorMessages.describe(_:)`); ContentView zeigt
  Fehler jetzt einheitlich als Statuszeile UND Alert (`handleError`). `AIError`/`CardDAVError`
  mit spezifischen Meldungen für 401/403 („Key bzw. iCloud-Zugangsdaten in den Einstellungen prüfen“)
  und 429 („wird nach kurzem Warten automatisch erneut versucht“).
- Export-Historie: neues Modul `History` — `ExportHistory` speichert die letzten 20 Exporte in
  UserDefaults (Codable: Zeitstempel, Kontaktname, Ziel iCloud/.vcf, href/Pfad, Ergebnis
  ok/fehler mit Meldung; neueste zuerst). UI: aufklappbarer Bereich „Verlauf“ (DisclosureGroup)
  im Hauptfenster. Eintrag wird nach jedem .vcf-Export und iCloud-Upload geschrieben;
  `VCardFileWriter.save` liefert dazu jetzt `VCardSaveResult` (saved/cancelled/failed).
- Komfort: Button „Kontakt verwerfen“ (setzt `hasContact` zurück) und das Signaturfeld wird
  nach erfolgreichem iCloud-Upload geleert.
- Unit tests: `RetryTests` (Erfolg nach 2. Fehlversuch, Abbruch nach max. Wiederholungen,
  kein Retry bei 4xx, Backoff-Reihenfolge 1s/2s, Klassifikation 429/5xx vs. 4xx — mit injizierter
  Sleep-Closure) und `ExportHistoryTests` (Codable-Roundtrip, neueste zuerst, Cap auf 20 Einträge,
  clear, Namens-Fallback).
- App version 0.8.0 (build 11).

## [0.7.0] — 2026-12-18

### Added
- M5: Duplikat-Erkennung + Merge-UI mit Approve/Deny pro Feld (Spec §8 Punkt 6, §9).
  Neues Modul `Merge`: `ContactMerger` (Feldvergleich bestehend vs. neu als Merge-Zeilen;
  Default-Regel laut Spec §9: Feld übernehmen, wenn im bestehenden Kontakt leer —
  Telefon-/E-Mail-Einträge, die es dort schon gibt, gelten als „nicht leer"; gemergter
  Contact behält id/uid des bestehenden, genehmigte Tel-/E-Mail-Einträge werden ergänzt,
  nie dupliziert) und `MergeView` (Sheet, zweispaltig „In iCloud" vs. „Neu", pro Feld
  Toggle Approve/Deny, Buttons „Übernehmen & speichern" / „Abbrechen").
- `CardDAVClient`: die Duplikat-Prüfung liefert jetzt die bestehende vCard inkl. href + etag
  (`ExistingContact` / `DuplicateMatch` in `DuplicateMatcher`); `resolveUploadTarget(for:)`
  (`.new(addressBook:)` vs. `.duplicate(match:)`), `createNew(contact:addressBook:)`
  (PUT `<uuid>.vcf` wie bisher) und `updateExisting(href:etag:contact:)` — PUT auf die
  bestehende href mit Header `If-Match: <etag>`, Body = gemergte vCard.
  `makeRequest` baut den If-Match-Header.
- ContentView-Flow: „In iCloud speichern" → bei Duplikat MergeView-Sheet mit beiden
  Kontakten; „Übernehmen & speichern" merged und lädt per PUT mit If-Match hoch
  (Statusmeldung mit href); ohne Duplikat direkt PUT wie bisher.
- Unit tests: `MergeTests` (leer → übernehmen, gefüllt → bestehend behalten, explizites
  Deny, explizites Approve, Tel/E-Mail nicht dupliziert, id/uid des bestehenden bleibt
  erhalten) sowie in `CardDAVTests` If-Match-Header im Request-Building, Update-Request
  auf die bestehende href inkl. gemergtem Body und Duplikat-Fixture mit href + etag.
- App version 0.7.0 (build 10).

### Fixed
- `VCardTests.testRoundTripPreservesCoreFields` schlug seit v0.5.0 fehl, weil das Equatable
  von Phone/Email/Contact die zufälligen UUIDs verglich, die ein vCard-Roundtrip neu vergibt.
  Equatable vergleicht jetzt fachliche Inhalte: Phone (type+number), Email (type+address),
  Contact (fachliche Felder ohne id/createdAt/updatedAt/sourceSignature). Test ist grün.

## [0.6.0] — 2026-12-18

### Added
- M4: CardDAV-Client + direkter iCloud-Upload. Neues Modul `CardDAV` im App-Target:
  `CardDAVClient` (URLSession + Basic Auth mit Apple-ID + app-spezifischem Passwort;
  Flow GET `https://contacts.icloud.com/.well-known/carddav` → principal-URL,
  PROPFIND Depth:0 principal → addressbook-home-set, PROPFIND Depth:1 home-set →
  Addressbook-URL, bestehende Kontakte via PROPFIND Depth:1 auf das Addressbook laden,
  neuer Kontakt via PUT `<uuid>.vcf` mit `Content-Type: text/vcard; charset=utf-8`),
  `CardDAVMultistatusParser` (Foundation XMLParser, namespace-Präfix-agnostisch; liest
  href, getetag, current-user-principal, addressbook-home-set, resourcetype/addressbook
  und address-data) und `DuplicateMatcher` (Duplikat-Erkennung nach Spec §8: exakte
  E-Mail OR gleiche Telefonnummer (normalisiert, `00`→`+`) OR Name+Firma — bei Duplikat
  KEIN Upload, sondern Fehler „Kontakt existiert bereits in iCloud: <Name>“).
- Settings: neue Section „iCloud“ — Apple-ID + app-spezifisches Passwort
  (appleid.apple.com → App-spezifische Passwörter), gespeichert in der Keychain unter
  Service „Signature2Contact“, Accounts `icloud.appleId` und `icloud.appPassword`
  (mit Buttons speichern/löschen, KeychainManager wiederverwendet).
- Hauptfenster: Button „In iCloud speichern“, aktiv sobald ein Kontakt geparst ist und
  iCloud-Credentials hinterlegt sind; Status-Meldung mit Erfolg (href) bzw. Fehler
  (inkl. Duplikat-Hinweis).
- Unit tests (`CardDAVTests`): XMLParser-Tests mit PROPFIND-Fixtures
  (well-known → principal, principal → home-set, home-set → addressbook href,
  Addressbook → vCard-hrefs + getetag + address-data → VCardDecoder), URL-Helfer,
  Request-Building (Basic-Auth-Header, PROPFIND/PUT-Request inkl. vCard-Body) und
  Duplikat-Matching (E-Mail case-insensitiv, Telefonnummern-Formate, Name+Firma,
  leere Felder matchen nicht). HTTP selbst wird nicht getestet.
- App version 0.6.0 (build 9).

### Fixed
- `VCardFileWriter`: `UTType.vcf` existiert im SDK von Xcode 27 nicht mehr —
  stattdessen `UTType(filenameExtension: "vcf")` (kompatibel mit alten und neuen SDKs).
- Test-Target: `TEST_HOST` + `BUNDLE_LOADER` ergänzt (Debug + Release), damit das
  Test-Bundle die App-Symbole linken kann (`@testable import`); ohne die Settings
  schlägt das Linken des Test-Bundles auf neueren Xcode-Versionen fehl.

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
