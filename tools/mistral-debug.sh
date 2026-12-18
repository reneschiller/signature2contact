#!/bin/bash
# Troubleshooting: repliziert den exakt gleichen Request, den die App an Mistral sendet.
# Liest den API-Key direkt aus der macOS-Keychain (Service "Signature2Contact", Account "apiKey.Mistral").
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"

KEY="$(security find-generic-password -s "Signature2Contact" -a "apiKey.Mistral" -w 2>/dev/null || true)"
if [ -z "$KEY" ]; then
    echo "Kein Key in der Keychain gefunden (Service=Signature2Contact, Account=apiKey.Mistral)."
    echo "Bitte in der App unter Einstellungen zuerst speichern, oder Key manuell eingeben:"
    read -s -p "Mistral API-Key: " KEY
    echo
fi

echo "== Request an https://api.mistral.ai/v1/chat/completions =="
curl -sS -w "\n--- HTTP %{http_code} ---\n" \
    https://api.mistral.ai/v1/chat/completions \
    -H "Authorization: Bearer $KEY" \
    -H "Content-Type: application/json" \
    --data @"$SCRIPT_DIR/mistral-debug-body.json"
