# Issue template: Automatic classification of email addresses

**Title:**
```
Feature: automatic classification of email addresses from the signature (private vs. business)
```

**Labels:** `enhancement`

**Body:**
```
## What
Classify email addresses extracted from a signature as private or business automatically — no manual sorting in the contact preview.

## How
- Primary method is local, fast, and needs no AI call: match the domain against a local freemail list (e.g. gmail.com, web.de, gmx.de, yahoo.*, outlook.com, hotmail.com, icloud.com -> private) and against the company/website domain of the parsed contact (-> business).
- Default for unknown domains: business (signature context), decided by local rules.
- Edge cases (unknown or ambiguous domains): the connected AI service may be used to verify — only then, and only for those cases.

## Acceptance criteria
- [ ] Contact preview shows emails pre-classified as private/business without manual action.
- [ ] Rules live in their own testable unit (domain -> type), with unit tests for freemail list, company domain, default.
- [ ] AI fallback is only invoked for explicitly unknown domains and is covered by tests (mocked).
```
