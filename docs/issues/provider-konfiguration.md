# Issue-Vorlage: Provider über Konfiguration anbinden (Rest von Feature 4)

**Titel:**
```
AI-Provider rein über Konfiguration anbinden (Endpoint/Auth/Prompt/Modell ohne Code-Änderung)
```

**Labels:** `enhancement`, `post-mvp`

**Body:**
```
Owner-Feature 4, Reststück (Post-MVP). Das agnostische Signatur-Output-Format ist bereits umgesetzt: zentrales JSON-Schema + System-Prompt in `AIParser`, strukturell identische Antworten aller Dienste (Mistral, OpenAI), keine dienstspezifische Aufbereitung in der App (seit M2/M2b, verifiziert in v0.3.0–v0.4.0).

Offen: Künftige AI-Dienste (z. B. lokales Ollama, Anthropic, Gemini) sollen ohne Code-Änderung angebunden werden — nur über Konfiguration (Endpoint, Auth-Header-Schema, Modell, Prompt/Response-Format). Vorschlag: `AIProviderConfig` (Codable, in Settings editierbar/erweiterbar), `AIParser` routet anhand der Config; Defaults für Mistral/OpenAI bleiben im Code.

Akzeptanz: Neuer Dienst über Config in den Einstellungen einrichtbar, „Signatur parsen“ funktioniert ohne Rebuild. Tests: Config-Decode, Routing auf richtige Config.
```
