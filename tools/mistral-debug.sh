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

OUT="$(mktemp)"
trap 'rm -f "$OUT"' EXIT
echo "== Request an https://api.mistral.ai/v1/chat/completions ==" >&2
HTTP_CODE="$(curl -sS -o "$OUT" -w "%{http_code}" \
    https://api.mistral.ai/v1/chat/completions \
    -H "Authorization: Bearer $KEY" \
    -H "Content-Type: application/json" \
    --data @"$SCRIPT_DIR/mistral-debug-body.json")"
echo "HTTP $HTTP_CODE — Body reines JSON auf stdout, pipebar nach jq" >&2
cat "$OUT"
