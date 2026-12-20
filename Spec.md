# Signature2Contact — Product Spec

> Repo copy of the spec. Keep this file and any working copy in sync (see section 15).
> Filename is `Spec.md` (kept from the project start; case-insensitive on macOS).

## 1. Vision

Signature2Contact is a small native macOS app that turns an email signature (plain text, copy & paste) into a structured contact using an AI service (Mistral or OpenAI, with the user's own API key), and exports that contact directly into the user's iCloud contacts (CardDAV) or as a `.vcf` file (e.g. for manual import into Outlook).

Why it exists: business calls run on a private iPhone (dual SIM), and the Contacts app on the work Mac is not connected to iCloud — so iCloud contacts are unreachable from the work machine. Email signatures contain all the contact data, but only as unstructured text.

## 2. Core Requirements

**Must have** (all implemented, MVP complete in v0.8.3)
1. Paste a signature as plain text; AI parses it into a structured contact (Mistral or OpenAI, user's own API key, stored in the macOS Keychain). Structured output via a fixed JSON schema (`response_format: json_schema`), identical for all providers — no provider-specific parsing in the app.
2. Editable contact preview in the main window (fields, phone/email lists with add/remove).
3. Export as vCard 4.0 (`.vcf`) via save panel — for manual import into Outlook/Microsoft.
4. Direct upload to iCloud contacts via CardDAV (`contacts.icloud.com`, Basic Auth with Apple ID + app-specific password, stored in Keychain).
5. Duplicate detection before upload (exact email OR normalized phone OR name+company). On duplicate: merge dialog with Approve/Deny per field (default: take the new value if the existing field is empty), then update the existing vCard via PUT with `If-Match: <etag>`. Without duplicate: PUT `<uuid>.vcf`.
6. Settings window (separate `Settings` scene, Cmd+, / button): AI provider picker (Mistral default, OpenAI), API keys per provider in Keychain, iCloud credentials in Keychain.
7. Robustness: retry with backoff for AI/CardDAV calls (network errors, HTTP 429/5xx; max 2 retries, 1s/2s; no retry on 4xx), central German error messages, export history (last 20, UserDefaults) shown as "Verlauf" in the main window.

**Should have** (backlog — each is a GitHub issue, see section 16)
8. Connection tests for AI service and iCloud with green/red status indicator in Settings (incl. short cause: token invalid / service unreachable / quota exhausted).
9. Automatic classification of email addresses from the signature (private vs. business): local domain rules (freemail list → private, company domain → business), AI fallback only for unknown domains.
10. Live processing log during parsing/upload (step-by-step instead of just a spinner).
11. Configurable model selection: model list fetched dynamically from the provider (`GET /v1/models`) on demand in Settings, persisted, with a recommendation for the signature use case.
12. Providers attachable purely via configuration (endpoint/auth/prompt/model) — no code change.

**Out of scope for v1**
- Own server / web app / cloud component.
- Microsoft Graph API (Outlook import is manual via `.vcf`).
- `.eml` file processing (input is plain signature text only; possible future issue).
- Automatic updates via Sparkle — **implemented in v0.10.0 (Issue #6)**.

## 3. User Flows

### Flow A: signature → contact → .vcf
1. User pastes a signature into the main window and clicks "Signatur parsen".
2. App calls the configured AI provider with the central JSON schema; the parsed contact appears in the editable preview.
3. User edits if needed, clicks "Als .vcf exportieren", picks a location (`<LastName>_<FirstName>.vcf`).
4. Entry appears in "Verlauf".

### Flow B: signature → contact → iCloud
1. Same as Flow A, then "In iCloud speichern".
2. App loads existing contacts via CardDAV and checks for duplicates.
3. No duplicate → PUT new vCard; success message + history entry.
4. Duplicate → merge sheet ("In iCloud" vs. "Neu", Approve/Deny per field) → on approve, PUT with `If-Match` updates the existing contact; no duplicate is created.

### Flow C: settings
1. Cmd+, (or "Einstellungen …") opens the Settings window.
2. Provider picker (Mistral/OpenAI); API key per provider saved in Keychain (`apiKey.<Provider>`).
3. iCloud section: Apple ID + app-specific password saved in Keychain (`icloud.appleId` / `icloud.appPassword`).

## 4. UI Specification

Main window (workspace only, no settings here):
- Title "Signature2Contact" in the content, button "Einstellungen …" top right. The **window title bar** shows the app version from the Info.plist, e.g. "Signature2Contact 0.11.0 (18)" (Issue #8, `AppInfo.windowTitle`).
- Signature `TextEditor` (monospaced).
- Buttons: "Signatur parsen", "Als .vcf exportieren" (enabled after parse), "In iCloud speichern" (enabled after parse + iCloud credentials), "Kontakt verwerfen".
- Editable contact preview (`ContactEditorView`: text fields, phone/email rows with type picker + remove, add buttons, address fields) once a contact was parsed.
- Status line (success/error, plain German) and "Verlauf" disclosure group (export history).

Settings window (`SettingsView`, `Settings` scene): provider segmented picker, SecureField for API key + save/delete buttons (Keychain), iCloud section (Apple ID, app-specific password, save/delete), status message. The Settings window title also carries the version. The **Updates** section (since v0.10.0, Issue #6) shows the Sparkle toggles plus — since v0.11.0 (Issue #8) — two rows "Aktuelle Version" (from Info.plist) and "Neue Version" (newest item of the signed appcast at `SUFeedURL`, marked "Update verfügbar"/"aktuell"; reloaded on "Jetzt nach Updates suchen").

## 5. Preferences (Settings scene)

| Setting | Default | Notes |
| --- | --- | --- |
| AI provider | Mistral | persisted in UserDefaults (`selectedProvider`); OpenAI available |
| API key per provider | — | Keychain only (service `Signature2Contact`, account `apiKey.<Provider>`), never logged |
| iCloud Apple ID / app-specific password | — | Keychain accounts `icloud.appleId` / `icloud.appPassword`; app-specific password from appleid.apple.com |
| Export history | last 20 entries | UserDefaults, newest first |

## 6. Technical Foundation

- **Platform / language:** Swift 5 + SwiftUI, Xcode project, macOS 14+ deployment target, bundle id `com.reneschiller.Signature2Contact`. Ad-hoc signing (personal use).
- **App shape:** regular windowed app; Settings via SwiftUI `Settings` scene.
- **Modules:** `App` (ContentView), `Settings` (SettingsView), `Models` (Contact/Phone/Email/PostalAddress, Codable with optional `id` via `decodeIfPresent`), `AIParser` (provider switch, central `systemPrompt` + `contactSchema`, `ContentValue`/`ChatMessage` for string-or-block-array content, `parsedContact(from:)`, `AIError`), `MistralClient` (`api.mistral.ai/v1/chat/completions`, model `mistral-large-latest`), `OpenAIClient` (`api.openai.com/v1/chat/completions`, model `gpt-4o-mini`), `VCard` (Encoder/Decoder vCard 4.0, FileWriter via NSSavePanel), `CardDAV` (Client + multistatus XMLParser + DuplicateMatcher), `Merge` (ContactMerger + MergeView), `Network/Retry`, `History/ExportHistory`, `Keychain/KeychainManager` (Security framework).
- **Network:** URLSession, HTTPS only, Basic Auth for CardDAV, Bearer for AI APIs.
- **Persistence:** macOS Keychain (secrets), UserDefaults (provider, history).
- **KI response handling:** `response_format: json_schema` (strict) with the central contact schema. Note: Mistral `mistral-large-latest` returns `message.content` as an **array of content blocks** (thinking + text) — the app takes the first `type == "text"` block as the JSON (v0.8.2); `message.parsed` is the fallback. `id`/timestamps are optional when decoding (v0.8.3). Raw response bodies are NSLog-logged for troubleshooting (never the API key); debug script `tools/mistral-debug.sh` replicates the exact request (key read from Keychain).
- **CardDAV flow (iCloud-verifiziert, v0.11.3):** `GET /.well-known/carddav` liefert bei iCloud **400 "Invalid resource URL"** — Discovery geht stattdessen per `PROPFIND Depth:0` auf die Root `https://contacts.icloud.com/` → `current-user-principal` → `PROPFIND Depth:0` auf principal → `addressbook-home-set` (absolute URL, z. B. `https://pNN-contacts.icloud.com/...`) → `PROPFIND Depth:1` → addressbook URL → `PROPFIND Depth:1` liefert hrefs + etags (iCloud liefert `card:address-data` im PROPFIND **nicht**, propstat 404 — vCards werden per `GET` auf die jeweilige `.vcf`-href geladen) → PUT new `<uuid>.vcf` or PUT with `If-Match` on existing href.
- **CI / releases:** GitHub Actions on `macos-15`: `build.yml` (xcodebuild build + test on push/PR), `release.yml` (tag `v*.*.*` → build Release → zip app + `Install-Update.command` + README → GitHub Release).

## 7. Permissions & First Run

- No system permissions (no Accessibility etc.). Keychain access needs no entitlement (hardened runtime off).
- First launch from a downloaded zip: Gatekeeper quarantine is removed by `Install-Update.command` (double-click it after unzipping — it installs to /Applications and launches); manual fallback: `xattr -d com.apple.quarantine` + right-click → Open.
- First run in Settings: enter AI API key (console.mistral.ai / platform.openai.com) and iCloud app-specific password.

## 8. Known Constraints (accepted by design)

- AI quality depends on the provider/model; signatures in German and English work, other languages untested.
- Mistral may answer with reasoning/thinking blocks — handled since v0.8.2.
- CardDAV/iCloud requires an app-specific password (not the main Apple ID password).
- iCloud/CardDAV auth failures surface as URLError **-1012** (`NSURLErrorUserCancelledAuthentication`, NOT a certificate error): contacts.icloud.com answers Basic Auth with HTTP 401 + `WWW-Authenticate` challenge (e.g. Apple ID not iCloud-enabled, or wrong app-specific password) and URLSession turns that into -1012 instead of returning the 401. The app maps -1012 → „Zugangsdaten falsch (401)“; real TLS certificate errors are -1200/-1202/-1203/-1204 (corporate MITM proxy without root CA in the **System keychain**, or wrong system clock) → „Server-Zertifikat nicht vertraut …“. See `URLErrorCause`/`ConnectionStatus` (Issue #7, corrected in v0.11.1) and README Troubleshooting. Local verification: DNS answers (Pi-hole included) match public DNS, the Apple certificate chain validates via SecTrust, curl gets a plain 401.
- KI and CardDAV HTTP calls are not unit-testable without network — covered by fixtures/mocks + owner testing.

## 9. Development Phases

The initial build phase is complete: MVP (former milestones M1–M6) shipped as v0.1.0–v0.8.3, current version **v0.8.3** (build 14). All ongoing work is organized as **GitHub Issues** — see section 16 ("Issue-based workflow").

## 10. Testing Strategy

- **Framework:** XCTest (`Signature2ContactTests`, 78 tests as of v0.8.3). CI workflow (GitHub Actions, macos-15) runs `xcodebuild build` + `test` (Release) on every push/PR; app target has `ENABLE_TESTABILITY = YES` in Debug and Release.
- **Testable by design:** network/system parts behind small testable functions (`parseResponse(data:)`, `ContactMerger`, `DuplicateMatcher`, CardDAV XML parser with fixtures, `Retry` with injectable sleep).
- **Unit tests per issue:** each issue adds tests for the behavior it changes.
- **Not automatically testable (accepted):** real AI API calls, real CardDAV/iCloud calls, real Keychain prompts. Covered by the issue's acceptance checklist, run by the owner after each release on the standalone app.
- **Definition of Done for every issue:** build + tests pass (CI green), the app launches, the owner has clicked through the changed behavior on the release build, and this spec is updated if behavior changed.

## 11. Acceptance Criteria (v1) — all met in v0.8.3

- [x] Paste signature → AI parses into editable structured contact (Mistral + OpenAI, own API key).
- [x] Export as `.vcf` (vCard 4.0) for Outlook import.
- [x] Direct iCloud upload via CardDAV with Apple ID + app-specific password.
- [x] Duplicate detection + merge dialog (Approve/Deny per field), update via `If-Match`, no duplicates created.
- [x] Settings window with provider + keys + iCloud credentials (Keychain only).
- [x] Retry, central error messages, export history.
- [x] CI build+test green on every push; releases as tagged zips with install script.

## 12. Working Rules for the Agent

- Always build and run tests before declaring a task done.
- One issue per session; never change code outside the current issue.
- Every issue runs in a **fresh agent session**. The session starts by reading `Spec.md`, `PROGRESS.md`, and the GitHub issue; the repo is the only memory, chats are disposable.
- Keep `PROGRESS.md` in the repo root: current issue, status, known issues, what the owner should check next. Update it at the end of every issue.
- After each issue: update this spec if behavior changed, commit with a clear message, push to the GitHub repo.
- Explain every change in plain, non-technical language for review.

## 13. Builds, Releases & Owner Testing

- After every completed issue the agent builds the standalone app (Release) and attaches it as a zip to a GitHub Release; CI builds it via `release.yml` on the tag push.
- **Release tags:** semantic tags (`v0.8.3`, `v0.8.4`, `v0.9.0`; PATCH for bugfixes, MINOR for features); the tag must always match `MARKETING_VERSION` in the Xcode project. Each version gets a `CHANGELOG.md` line.
- **Release zip contents:** `Signature2Contact.app` + `Install-Update.command` + `README.md` (flat).
- **Release notes:** the release body is the `CHANGELOG.md` section of that version — `release.yml` extracts it automatically via `tools/release-notes.py` and appends a one-line build note. Rule: every issue adds its CHANGELOG entry in the same commit as the code, so release notes are never empty.
- **Build numbers:** every published build uses a unique, increasing `CURRENT_PROJECT_VERSION` (Sparkle detects updates by version + build number).
- **Same version, new build (owner rule, 2026-12-19):** multiple iterations inside ONE issue stay on the same version (`MARKETING_VERSION` + tag unchanged) and only bump `CURRENT_PROJECT_VERSION`. A re-release under the same tag updates the release in place: assets are replaced (`gh release upload --clobber`), the signed `appcast.xml` on `main` is regenerated, and the release notes are extended. A new version/tag is created only when the issue is finished and accepted (or a new issue starts).
- The owner always tests the **standalone app** from the Release zip (via `Install-Update.command`), never a debug build inside Xcode.
- **Signing:** ad-hoc is enough for personal use; distribution to others would need a real signing + notarization issue.
- **Sparkle appcast (since v0.10.0, Issue #6):** every release also publishes a signed `appcast.xml` (repo root, committed to `main` and attached as an asset to the GitHub release). It is signed locally on the owner's Mac with Sparkle's `sign_update` and the private EdDSA key, which lives only locally (`~/SparkleKeys/signature2contact_private.pem` + Keychain entry `Sparkle.Signature2Contact`) and never in the repo or CI. The public key is in the app's `Info.plist` (`SUPublicEDKey`); the feed URL is `SUFeedURL`.

## 14. Decisions

1. App name: Signature2Contact; repo: github.com/reneschiller/signature2contact (public since 2026-12-18, was private before).
2. Spec file: `Spec.md` (kept; case-insensitive same as SPEC.md on macOS).
3. GitHub Issues are written in **English**, plain language (per template); spec/docs in the repo stay German.
4. First AI provider: Mistral, then OpenAI; unified JSON-schema output (agnostic output format, owner feature 4 — implemented since M2/M2b).
5. Input: copy & paste of plain signature text.
6. iCloud: direct CardDAV upload from the app (Apple ID + app-specific password, Keychain).
7. Microsoft/Outlook: manual import via `.vcf` (no Graph API).
8. Duplicates: merge dialog with Approve/Deny per field; update existing vCard via `If-Match`.
9. UI: main window = workspace only; settings in separate Settings scene (Cmd+,).
10. Secrets (API keys, iCloud password) only in the macOS Keychain, never logged; HTTPS only; ad-hoc signing.
11. Releases: GitHub Actions build the app on tag `v*.*.*`; zip contains app + Install-Update.command + README; owner tests the release build.

## 15. Setup Steps for the Owner (non-technical)

1. Repo: https://github.com/reneschiller/signature2contact (public).
2. `Spec.md` committed in the repo. Keep spec and working copy in sync: after every spec change, update the repo file the same way.
3. The coding agent signs into GitHub when it first asks (needs push access) — local git push already works.
4. Work is organized as **GitHub Issues** (section 16). For each issue, start a fresh agent session in the project folder with the standard prompt from section 16.
5. Download the release for the issue, click through its acceptance checklist, give plain-language feedback (screenshots for anything visual), then close the issue.

## 16. Issue-based workflow

**Status:** the initial build phase is complete (v0.8.3). All ongoing work is organized as **GitHub Issues** in this repo.

### Backlog rules

- Every improvement, extension, or bug becomes **one GitHub Issue** (English, plain language, understandable without programming knowledge).
- An issue states: **what** should change, **why**, and **acceptance criteria as a checklist** (what the owner verifies by hand).
- **Size rule:** one issue = one fresh agent session. If an issue is too large, split it into two issues before implementation.
- **Bug issues** are titled "Bug: ..." and include steps to reproduce plus expected vs. actual behavior.
- The **owner** creates and prioritizes issues; the agent never invents issues on its own. (Note 2026-12-18: the API connector uses the MistralAI OAuth token without write scope (403 on writes), but the fine-grained PAT "MistralVibeCode" (read/write on all repos) works via local API calls — the agent creates/reads/updates/closes issues with it. Backlog issues created from `docs/issues/`: #1 model selection, #2 connection tests, #3 email classification, #4 live log, #5 provider config.)

### Current backlog (prepared issue texts in `docs/issues/`, English; record issue numbers here once created)

1. Connection tests for AI service and iCloud (status indicators in Settings) — owner features 1+2 — Issue #2 — **implemented in v0.9.0** (Settings: "Verbindung testen" per AI provider via `GET /v1/models` and for iCloud via PROPFIND Depth:0 on the contacts.icloud.com principal; green/red indicator with short cause; mapping in `ConnectionStatus`, unit-tested)
2. Automatic classification of email addresses (private vs. business, local domain rules + AI fallback) — owner feature 3 — Issue #3
3. Live processing log during signature processing — owner feature 5 — Issue #4
4. Configurable model selection (dynamic model list via API, persisted, recommendation) — owner feature 6 — Issue #1
5. Attach AI providers purely via configuration — rest of owner feature 4 — Issue #5
6. Automatic in-app updates via Sparkle 2 (signed `appcast.xml` in repo on main + as release asset, Settings toggles bound to `SPUUpdater`, `CURRENT_PROJECT_VERSION` bump per release, private key only local: Keychain + file outside repo) — Issue #6 — **implemented in v0.10.0** (Sparkle 2 via SPM `from: "2.6.4"`, `SUFeedURL`/`SUPublicEDKey` in app `Info.plist`, Settings section "Updates" bound to the real `SPUUpdater`, signed `appcast.xml` committed to main + attached as release asset; private EdDSA key only local: `~/SparkleKeys/signature2contact_private.pem` + Keychain `Sparkle.Signature2Contact`, never in repo/CI)
7. Show the app version in the window title bar and in Settings → Updates ("Aktuelle Version" + "Neue Version" from the signed appcast) — Issue #8 — **implemented in v0.11.0** (`AppInfo` reads `CFBundleShortVersionString`/`CFBundleVersion`, `AppcastParser` parses the first appcast `<item>`, `UpdateFeed` fetches `SUFeedURL`; unit-tested in `SparkleConfigTests`)
8. Precise hint text when iCloud credentials are rejected (401): "Zugangsdaten falsch (401) — iCloud-fähige Apple-ID + app-spezifisches Passwort (appleid.apple.com) nötig" — Issue #9 — **implemented in v0.11.2** (iCloud requires an iCloud-enabled Apple ID and an app-specific password, not the main password)

### Bugs
- iCloud connection test / upload fails: `NSURLError -1012` — Issue #7 — **fixed in v0.10.1, corrected v0.11.1, discovery fixed v0.11.3; owner-verified and closed**: -1012 is `NSURLErrorUserCancelledAuthentication` (iCloud 401 + Basic challenge; Apple ID must be iCloud-enabled + app-specific password), real cert errors -1200/-1202… → `.certificateUntrusted`, -1001 → `.timeout`; additionally iCloud answers `GET /.well-known/carddav` with 400 — discovery now via `PROPFIND Depth:0` on the root, and existing vCards are fetched via GET per `.vcf` (iCloud returns no address-data in PROPFIND). Full mapping in `URLErrorCause`/`ConnectionStatus`, CardDAV NSLog logging (never the Authorization header), unit-tested
- Umlauts corrupted on export (`Straße` -> `Stra√üe`, UTF-8 read as MacRoman) in .vcf and iCloud upload — Issue #10 — **fixed in v0.11.3 (build 23, re-releases under the same tag v0.11.3)**: (1) all String↔Data conversions on the export paths are explicitly UTF-8 (vCard 4.0 = UTF-8, RFC 6350 §3.3) — single `VCardEncoder.encodeData` (`Data(vCard.utf8)`) for both CardDAV PUT bodies with `Content-Type: text/vcard; charset=utf-8`, `.vcf` file written as UTF-8 **with BOM** (`VCardFileWriter.write`), `VCardDecoder` strips a leading BOM; (2) live-verified against contacts.icloud.com: iCloud stores the PUT body byte-correct, but the iPhone reads vCard TEXT values without a `CHARSET` parameter as MacRoman — therefore `VCardEncoder` appends `;CHARSET=UTF-8` to all TEXT properties (FN, N, ORG, TITLE, ADR, NOTE), which iCloud accepts and stores 1:1 at vCard 4.0 (a BOM in the HTTP body is rejected by iCloud with 403, so BOM only in the file); unit tests prove UTF-8 bytes (ß = `C3 9F`, € = `E2 82 AC`), CHARSET params, round-trip (decoder ignores CHARSET), PUT body bytes and FileWriter output; owner verifies on the release build (.vcf in TextEdit, iCloud upload on iPhone)

Further ideas (to be turned into issues by the owner if wanted): `.eml` file input, Microsoft Graph API import.

### Versioning per issue

- Bugfix issue → **PATCH** bump (0.8.x); feature or improvement issue → **MINOR** bump (0.x.0); breaking changes only with an explicit owner decision → **MAJOR** bump.
- App version, GitHub release tag, and CHANGELOG line must always match.
- **The version is set once per issue.** Iterations inside the same issue do NOT get a new version/tag — only `CURRENT_PROJECT_VERSION` is increased and the existing release under the same tag is updated in place (see section 13). The next version/tag starts with the next issue.
- **Batching (owner option):** implementation stays one issue per session, but the owner may batch several completed issues into **one release**: a single version bump, one tag, one CHANGELOG block listing all issues of the batch.

### Standard prompt for every implementation session

```text
Read Spec.md and PROGRESS.md, then read GitHub issue #N.
Implement exactly this issue and nothing else, following the
issue-based workflow in the spec: bump the version as
appropriate, build and run the full test suite, commit and
push until CI is green, attach the release zip to the GitHub
Release tagged v<version> with plain-language notes, add the
CHANGELOG.md line, update PROGRESS.md, and update Spec.md if the
issue changes documented behavior. Explain every change in
plain, non-technical language. Never change anything outside
this issue. If anything is unclear or you are blocked, stop and
ask me instead of guessing. I am not a programmer.
```

### Owner acceptance

After each release the owner verifies the issue's acceptance criteria by hand on their machine, then closes the issue. An issue is only done when its checklist is fully ticked and the release is accepted.
