# Issue template: Configurable model selection

**Title:**
```
Feature: configurable model selection (model list fetched dynamically, persisted)
```

**Labels:** `enhancement`

**Body:**
```
## What
Instead of a hard-coded model (mistral-large-latest / gpt-4o-mini), let the user pick the model in Settings.

## How
- Available models are fetched dynamically from the connected provider (e.g. GET /v1/models with the key) — triggered manually in the Settings UI ("Refresh models"), not on every app start.
- Based on the model descriptions, the app recommends a suitable model for the signature use case (short reason shown in the UI).
- The selection is persisted (UserDefaults); the fetched model list is cached and only refreshed on demand.

## Acceptance criteria
- [ ] Per provider in Settings: model list (after manual refresh), selection persisted across app restarts, recommendation with reason visible.
- [ ] Unit tests: mapping of the model-list response to the UI model, persistence of the selection.
```
