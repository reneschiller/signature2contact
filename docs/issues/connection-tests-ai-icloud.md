# Issue template: Connection tests for AI service and iCloud

**Title:**
```
Feature: connection tests for AI service and iCloud (status indicators in Settings)
```

**Labels:** `enhancement`

**Body:**
```
## What
Add a connection test for each external service, shown as a compact status indicator in the Settings window (green: connection OK / red: error with a short cause).

## Why
The owner wants to see at a glance which connections work, without trial-and-error in the main window.

## Acceptance criteria
- [ ] AI service (Mistral/OpenAI): on button press, validate the stored API token and reachability of the service via a simple API call (e.g. GET /v1/models with the Bearer key).
- [ ] Clear error distinction: token invalid (401/403) / service unreachable (network, timeout) / quota exhausted (429).
- [ ] iCloud: same test for the stored credentials (Apple ID + app-specific password) via an authentication request (PROPFIND on the principal of contacts.icloud.com).
- [ ] Green/red indicator per service in the Settings window; on red, the short cause is shown next to it.
- [ ] Unit tests for the status mapping (401/403/429/network/timeout -> message); HTTP itself mocked/not tested.
```
