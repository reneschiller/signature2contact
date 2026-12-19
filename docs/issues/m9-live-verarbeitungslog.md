# Issue-Vorlage: M9 — Live-Verarbeitungslog

**Titel:**
```
M9: Live-Verarbeitungslog während der Signatur-Verarbeitung
```

**Labels:** `enhancement`, `post-mvp`

**Body:**
```
Owner-Feature 5 (Post-MVP).

Ziel: Während der Signatur-Verarbeitung zeigt die App ein transparentes Schritt-für-Schritt-Log statt nur eines Wartesymbols. Der Nutzer sieht in Echtzeit, welcher Schritt läuft, z. B.:
- „Signatur wird an den AI-Dienst gesendet“
- „Modell verarbeitet Eingabe“
- „Antwort wird geparst“
- „Kontakt wird gespeichert“ / „vCard wird erzeugt“ / „Upload zu iCloud …“

Das erleichtert das Verständnis der Verarbeitungsdauer und die Fehlereingrenzung, wenn ein Schritt hängt oder scheitert (Fehler landet an der passenden Stelle im Log).

Umsetzung: zentrale Log-Pipeline (z. B. `ProcessingLog` mit Schritten + Status, als ObservableObject an die UI gebunden), Log-Anzeige im Hauptfenster (z. B. aufklappbar unter dem Status), Schritte in AIParser/CardDAVClient/VCardFileWriter sauber instrumentieren.

Akzeptanz: Während „Signatur parsen“ und „In iCloud speichern“ erscheinen die Schritte live im Log; Fehler tauchen am korrekten Schritt auf.
```
