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
Die Titelleiste der App zeigt die laufende Version (z. B. „Signature2Contact
0.11.0 (18)“); in den Einstellungen unter „Updates“ stehen „Aktuelle
Version“ und „Neue Version“ (aus dem signierten Appcast gelesen).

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

## Troubleshooting

**„Zugangsdaten falsch (HTTP 401)“ (iCloud-Verbindungstest oder Upload)** —
häufigste Ursache: die Apple-ID hat **kein iCloud aktiviert** (z. B. eine externe
E-Mail-Adresse wie @posteo.com als Apple-ID ohne iCloud) oder das app-spezifische
Passwort ist falsch/widerrufen. contacts.icloud.com antwortet dann mit 401 +
Basic-Challenge; die App meldet das als „Zugangsdaten falsch (401)“ (technisch
`NSURLError -1012`, **kein** Zertifikatsfehler). Direkt geprüft: selbst mit gültigem
app-spezifischen Passwort kommt 401, solange die Apple-ID nicht iCloud-fähig ist.
Abhilfe: appleid.apple.com → mit der Apple-ID anmelden → iCloud aktivieren
(5 GB gratis) oder @icloud.com-Adresse nutzen; app-spezifisches Passwort
(2FA nötig) unter appleid.apple.com → „App-spezifische Passwörter“ neu erzeugen →
in den Einstellungen speichern → „Verbindung testen“ (erwartet: grün „Verbunden“).

**„Server-Zertifikat nicht vertraut“ (URLError -1200/-1202)** — echtes TLS-Problem,
typisch im Firmennetz mit TLS-Inspection (Proxy-Root-CA fehlt) oder bei falscher
Systemzeit:

1. **Systemzeit prüfen**: Systemeinstellungen → Allgemein → Datum und Uhrzeit →
   „Automatisch einstellen“ aktivieren.
2. **Root-CA des Proxys installieren**: Zertifikat der IT als .crt/.pem laden →
   Doppelklick → im **System**-Keychain ablegen und „immer vertrauen“ markieren.
3. Kontrolle im Terminal: `curl -vI https://contacts.icloud.com/.well-known/carddav`
   — andere Issuer-Kette als „Apple … CA“ bedeutet Proxy dazwischen.
   Alle CardDAV-Requests/Antworten werden per NSLog in der Console.app protokolliert
   (Tag `[CardDAV]`; Zugangsdaten werden nie geloggt).

**„iCloud nicht erreichbar“ / „Zeitüberschreitung“** — keine Internetverbindung
oder der Dienst antwortet nicht: WLAN/VPN prüfen, erneut testen.
DNS-Hinweis: ein Pi-hole im Netz ist unkritisch, solange `dig contacts.icloud.com`
normale Apple-IPs (17.248.x.x) liefert — so war es beim Owner verifiziert.

## Dateien im Repo

- `Spec.md` — Produktspezifikation (Source of Truth)
- `PROGRESS.md` — aktueller Stand und nächste Schritte
- `CHANGELOG.md` — Versionshistorie
- [Releases](https://github.com/reneschiller/signature2contact/releases) — fertige App-Zips, automatisch per GitHub Actions gebaut (Tag `v*.*.*`)
