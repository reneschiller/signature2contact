# Issue template: Live processing log

**Title:**
```
Feature: live processing log during signature processing
```

**Labels:** `enhancement`

**Body:**
```
## What
While a signature is being processed, show a transparent step-by-step log instead of only a spinner. The user sees in real time which step is running, e.g.:
- "Sending signature to the AI service"
- "Model is processing the input"
- "Parsing the response"
- "Saving the contact" / "Creating the vCard" / "Uploading to iCloud ..."

## Why
Better understanding of processing time, and easier troubleshooting when a step hangs or fails (the error appears at the correct step in the log).

## Acceptance criteria
- [ ] During "Signatur parsen" and "In iCloud speichern" the steps appear live in the main window (e.g. collapsible log under the status line).
- [ ] Errors land at the correct step in the log.
- [ ] Central log pipeline (e.g. ProcessingLog as ObservableObject) with steps instrumented in AIParser / CardDAVClient / VCardFileWriter; unit tests for step ordering and error placement.
```
