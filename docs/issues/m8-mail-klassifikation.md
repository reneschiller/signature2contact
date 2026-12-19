# Issue-Vorlage: M8 — Automatische Klassifikation von Mail-Adressen

**Titel:**
```
M8: Automatische Klassifikation von Mail-Adressen aus der Signatur (privat vs. dienstlich)
```

**Labels:** `enhancement`, `post-mvp`

**Body:**
```
Owner-Feature 3 (Post-MVP).

Ziel: Die App klassifiziert aus der Signatur extrahierte Mail-Adressen eigenständig als privat oder dienstlich — ohne manuelles Zutun, sauber sortiert im Kontakt.

Primäre Methode (lokal, schnell, ohne AI-Aufruf):
- Abgleich der Domain gegen eine lokale Freemail-Liste (z. B. gmail.com, web.de, gmx.de, yahoo.*, outlook.com, hotmail.com, icloud.com → privat).
- Domain der erkannten Firma (company + website-Domain) → dienstlich.
- Default bei unbekannt: geschäftlich (Signatur-Kontext), lokal regelbasiert.

Grenzfälle (unbekannte/mehrdeutige Domains): der verbundene AI-Dienst kann zur Verifikation herangezogen werden (nur dann, nicht lokal lösbar).

Akzeptanz: Kontakt-Vorschau zeigt E-Mails bereits korrekt als privat/geschäftlich vorab klassifiziert; Regelwerk als eigene testbare Einheit (Domain → Typ); AI-Fallback nur bei explizit unbekannten Domains und nur auf Nutzerwunsch/konfigurierbar.
```
