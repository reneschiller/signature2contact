# Signature2Contact — Progress

Source of truth for the product: [Spec.md](Spec.md). Changes: [CHANGELOG.md](CHANGELOG.md).

## Current milestone
M1 — Projektgerüst: **done**, released as `v0.2.1`: Xcode project, workspace-only main window, Settings scene (Cmd+, / „Einstellungen …"), Keychain for API keys, unit test target (XCTest), CI build+test on every push, release workflow (tag `v*.*.*` → zip with app + `Install-Update.command` + README as GitHub release asset).
M1b — UI-Split: **done**, released as `v0.2.0`.

## Current milestone
M2 — KI-Parsing: **done**, released as `v0.3.0` — Mistral-Client mit JSON-Schema, Signatur → Contact, editierbare Vorschau in der UI.
M2b — OpenAI-Client: **done**, released as `v0.4.0` — OpenAIClient an gleicher AIParser-Schnittstelle (`gpt-4o-mini`, gleiches contactSchema), Keychain-Account `apiKey.OpenAI`.
M2c — CI test step fix: **done**, released as `v0.4.1` — `ENABLE_TESTABILITY = YES` jetzt auch in der Release-Config des App-Targets, Mistral-Fixture in `AIParserTests` mit `id`-Feldern für phones/emails ergänzt.

## Next
M3 — vCard-Encoder + .vcf-Export.

## Known issues
- ~~CI test step (build.yml) red on main since v0.2.1~~ **fixed in v0.4.1**: the app
  target's Release config now sets `ENABLE_TESTABILITY = YES`, so
  `@testable import Signature2Contact` works in Release; the Mistral fixture in
  `AIParserTests` got `id` fields for phones/emails (synthesized Codable does not
  apply default values when decoding). `xcodebuild test` (Release) is green.
