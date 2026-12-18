# Signature2Contact — Progress

Source of truth for the product: [Spec.md](Spec.md). Changes: [CHANGELOG.md](CHANGELOG.md).

## Current milestone
M1 — Projektgerüst: **done**, released as `v0.2.1`: Xcode project, workspace-only main window, Settings scene (Cmd+, / „Einstellungen …"), Keychain for API keys, unit test target (XCTest), CI build+test on every push, release workflow (tag `v*.*.*` → zip with app + `Install-Update.command` + README as GitHub release asset).
M1b — UI-Split: **done**, released as `v0.2.0`.

## Current milestone
M2 — KI-Parsing: **done**, released as `v0.3.0` — Mistral-Client mit JSON-Schema, Signatur → Contact, editierbare Vorschau in der UI.
M2b — OpenAI-Client: **done**, released as `v0.4.0` — OpenAIClient an gleicher AIParser-Schnittstelle (`gpt-4o-mini`, gleiches contactSchema), Keychain-Account `apiKey.OpenAI`.

## Next
M3 — vCard-Encoder + .vcf-Export.

## Known issues
- CI test step (build.yml) is red on main since v0.2.1: the app target's Release
  config lacks `ENABLE_TESTABILITY = YES`, so `@testable import Signature2Contact`
  fails with "module was not compiled for testing". Pre-existing, not caused by M2b.
  Note for when that is fixed: synthesized Codable does not apply default values,
  so the Mistral fixture in `AIParserTests` (phones/emails without `id`) will fail
  to decode — the OpenAI fixture already includes `id`s. Fix either the fixtures or
  give `Phone`/`Email` a decoding default.
