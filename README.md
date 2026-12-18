# Signature2Contact

Eine kleine macOS-App: E-Mail-Signatur markieren und einfügen — die KI
(Mistral oder OpenAI, mit deinem eigenen API-Key) macht daraus einen
strukturierten Kontakt. Export direkt in deine iCloud-Kontakte (CardDAV)
oder als `.vcf`-Datei (z. B. für Outlook).

## Installation (STEP 1)

1. Unter [Releases](https://github.com/reneschiller/signature2contact/releases)
   die neueste Zip laden (z. B. `Signature2Contact-v0.3.0.zip`).
2. Zip entpacken — im Ordner liegen die App, `Install-Update.command` und diese README.
3. **Doppelklick auf `Install-Update.command`** (nicht die App direkt doppelklicken!).
   Das Skript entfernt die Quarantine, installiert die App nach `/Applications` und startet sie.

Manuelle Alternative: App nach `/Applications` ziehen, dann im Terminal
`xattr -d com.apple.quarantine /Applications/Signature2Contact.app` ausführen und die App
per Rechtsklick → „Öffnen" starten.

## API-Key

Beim ersten Start den API-Key von Mistral (`console.mistral.ai`) oder OpenAI
eingeben — wird nur in der macOS-Keychain gespeichert, nicht in der App im Klartext.

## Dateien im Repo

- `Spec.md` — Produktspezifikation (Source of Truth)
- `PROGRESS.md` — aktueller Stand und nächste Schritte
- `CHANGELOG.md` — Versionshistorie
- [Releases](https://github.com/reneschiller/signature2contact/releases) — fertige App-Zips, automatisch per GitHub Actions gebaut (Tag `v*.*.*`)
