# Signature2Contact

Eine kleine macOS-App: E-Mail-Signatur markieren und einfügen — die KI
(Mistral oder OpenAI, mit deinem eigenen API-Key) macht daraus einen
strukturierten Kontakt. Export direkt in deine iCloud-Kontakte (CardDAV)
oder als `.vcf`-Datei (z. B. für Outlook).

## Installation (STEP 1)

1. Unter [Releases](https://github.com/reneschiller/signature2contact/releases)
   die neueste Zip laden (z. B. `Signature2Contact-v0.8.0.zip`).
2. Zip entpacken — im Ordner liegen die App, `Install-Update.command` und diese README.
3. **Doppelklick auf `Install-Update.command`** (nicht die App direkt doppelklicken!).
   Das Skript entfernt die Quarantine, installiert die App nach `/Applications` und startet sie.

Manuelle Alternative: App nach `/Applications` ziehen, dann im Terminal
`xattr -d com.apple.quarantine /Applications/Signature2Contact.app` ausführen und die App
per Rechtsklick → „Öffnen" starten.

`Install-Update.command` bleibt die Erstinstallation und der manuelle Fallback —
für alle späteren Updates meldet sich die App von allein (siehe unten).

## Updates (ab v0.10.0)

Die App prüft automatisch nach neuen Versionen (Sparkle 2, signierter Appcast
`appcast.xml` auf `main` im Repo + als Release-Asset) und installiert sie
automatisch. In den Einstellungen (Cmd+,) unter „Updates“ lässt sich das
abschalten: „Automatisch nach Updates suchen“, „Updates automatisch
installieren“ (beide standardmäßig an) und „Jetzt nach Updates suchen“.

## Update-Signierung (nur relevant für den Owner)

Updates werden mit einem privaten EdDSA-Key (Sparkle `sign_update`) signiert.
Der private Key liegt **nur lokal auf diesem Mac** und darf niemals ins Repo
oder in CI gelangen:

- Datei: `~/SparkleKeys/signature2contact_private.pem` (chmod 600)
- macOS-Keychain: Service `Sparkle.Signature2Contact`, Account `privateKey`

**Wichtig: Backup des privaten Keys anlegen** (z. B. verschlüsseltes Backup /
Passwort-Manager). Geht der Key verloren, können keine Updates mehr signiert
werden — die App würde keine neuen Versionen mehr annehmen. Der öffentliche Key
(`SUPublicEDKey`) steckt in der `Info.plist` der App und ist nicht geheim.

## API-Key

Beim ersten Start den API-Key von Mistral (`console.mistral.ai`) oder OpenAI
eingeben — wird nur in der macOS-Keychain gespeichert, nicht in der App im Klartext.

## Dateien im Repo

- `Spec.md` — Produktspezifikation (Source of Truth)
- `PROGRESS.md` — aktueller Stand und nächste Schritte
- `CHANGELOG.md` — Versionshistorie
- [Releases](https://github.com/reneschiller/signature2contact/releases) — fertige App-Zips, automatisch per GitHub Actions gebaut (Tag `v*.*.*`)
