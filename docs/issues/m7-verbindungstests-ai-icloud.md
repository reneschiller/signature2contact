# Issue-Vorlage: M7 — Verbindungstests für AI-Dienst und iCloud

**Titel:**
```
M7: Verbindungstests für AI-Dienst und iCloud (Statusindikatoren in den Einstellungen)
```

**Labels:** `enhancement`, `post-mvp`

**Body:**
```
Aus der Owner-Feature-Liste (Post-MVP), Features 1 + 2.

Ziel: Auf Knopfdruck prüft die App, ob die hinterlegten Zugangsdaten funktionieren, und zeigt das als kompakter Statusindikator in den Einstellungen (grün: Verbindung steht / rot: Fehler mit Kurzursache).

AI-Dienst (Feature 1):
- Gültigkeit des API-Tokens + Erreichbarkeit des Dienstes per einfachem API-Call testen (z. B. GET /v1/models mit Bearer-Key).
- Klare Fehlerunterscheidung: Token ungültig (401/403) / Dienst unerreichbar (Netzwerk, Timeout) / Quota erschöpft (429).
- Indikator + Kurzursache in den Einstellungen (Section des jeweiligen Providers Mistral/OpenAI).

iCloud (Feature 2):
- Analoge Prüfung der iCloud-Credentials (Apple-ID + app-spezifisches Passwort) via Authentifizierungsanfrage (PROPFIND auf den principal von contacts.icloud.com).
- Gleicher Indikator in der Settings-Section „iCloud“.

Akzeptanz: In den Einstellungen zeigt ein grüner/roter Indikator je Dienst den Verbindungsstatus; bei Rot steht die Kurzursache dabei. Tests: Status-Mapping (401/403/429/Netzwerk/Timeout → Meldung), Indikator-Logik.
```
