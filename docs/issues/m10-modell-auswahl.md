# Issue-Vorlage: M10 — Konfigurierbare Modell-Auswahl

**Titel:**
```
M10: Konfigurierbare Modell-Auswahl (Modell-Liste dynamisch ermitteln, persistent speichern)
```

**Labels:** `enhancement`, `post-mvp`

**Body:**
```
Owner-Feature 6 (Post-MVP).

Ziel: Statt festem Modell (`mistral-large-latest` / `gpt-4o-mini`) wählt der Nutzer das Modell in den Einstellungen aus.

- Verfügbare Modelle werden dynamisch beim verbundenen Dienst ermittelt (z. B. `GET /v1/models` mit Key) — manuelle Auslösung über die Einstellungsseite („Modelle aktualisieren“), nicht bei jedem App-Start.
- Auf Basis der Modell-Beschreibungen empfiehlt die App ein passendes Modell für den Signatur-Anwendungsfall (kurze Begründung in der UI).
- Die Auswahl wird persistent gespeichert (UserDefaults), Modelle werden gecacht und nur auf Knopfdruck neu ermittelt.

Akzeptanz: In den Einstellungen pro Provider eine Modell-Liste (nach manuellem Refresh), Auswahl persistent, Empfehlung mit Begründung sichtbar. Tests: Mapping Modell-Liste → UI, Persistenz der Auswahl.
```
