# Issue template: Attach AI providers purely via configuration

**Title:**
```
Feature: attach AI providers purely via configuration (endpoint/auth/prompt/model without code changes)
```

**Labels:** `enhancement`

**Body:**
```
## What
The agnostic signature output format is already implemented: one central JSON schema + system prompt in `AIParser`, structurally identical responses from all connected services (Mistral, OpenAI) — no provider-specific parsing in the app.

What is still open: future AI services (e.g. local Ollama, Anthropic, Gemini) should be attachable without a code change — only via configuration (endpoint, auth header scheme, model, prompt/response format).

## Suggested approach
`AIProviderConfig` (Codable, editable/extendable in Settings), `AIParser` routes by config; defaults for Mistral/OpenAI stay in code.

## Acceptance criteria
- [ ] A new provider can be configured in Settings and "Signatur parsen" works without a rebuild.
- [ ] Unit tests: config decoding, routing to the correct config.
```
