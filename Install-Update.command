#!/bin/bash
#
# Install-Update.command — Signature2Contact installer / updater.
#
# Double-click this file after unzipping a release. It:
#   1. unpacks the accompanying app (if it is still packed in a zip),
#   2. removes the macOS quarantine attribute so the app opens without the
#      Gatekeeper security warning,
#   3. replaces the existing app in /Applications,
#   4. launches the new version.
#
# Usage: Install-Update.command [--no-launch] [destination folder]

set -u

APP_NAME="Signature2Contact.app"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
DEST_DIR="/Applications"
LAUNCH=1

usage() {
    cat <<EOF
Usage: Install-Update.command [--no-launch] [destination folder]

Installs or updates Signature2Contact:
  --no-launch          install but do not start the app afterwards
  destination folder   where to install the app (default: /Applications)
  -h, --help           show this help and exit
EOF
}

# --- argument handling -------------------------------------------------------
while [ $# -gt 0 ]; do
    case "$1" in
        -h|--help)
            usage
            exit 0
            ;;
        --no-launch)
            LAUNCH=0
            shift
            ;;
        --*)
            echo "Unknown option: $1"
            usage
            exit 1
            ;;
        *)
            DEST_DIR="$1"
            shift
            ;;
    esac
done

# --- find (or unpack) the accompanying app ------------------------------------
find_app() {
    local app
    for app in "$SCRIPT_DIR"/*.app; do
        if [ -d "$app" ]; then
            echo "$app"
            return 0
        fi
    done
    return 1
}

APP_PATH="$(find_app || true)"
if [ -z "$APP_PATH" ]; then
    # The app may still be packed in a zip next to this script — unpack it.
    unpacked=0
    for zip in "$SCRIPT_DIR"/*.zip; do
        [ -f "$zip" ] || continue
        echo "Unpacking $(basename "$zip") …"
        if unzip -o -q "$zip" -d "$SCRIPT_DIR"; then
            unpacked=1
        else
            echo "Warning: could not unpack $zip"
        fi
    done
    if [ "$unpacked" -eq 1 ]; then
        APP_PATH="$(find_app || true)"
    fi
fi

if [ -z "$APP_PATH" ]; then
    echo "Error: no $APP_NAME found next to this script (and no zip to unpack)."
    echo "Unzip the release completely first, then double-click Install-Update.command again."
    exit 1
fi

# --- remove the macOS quarantine attribute -----------------------------------
remove_quarantine() {
    xattr -d com.apple.quarantine "$1" >/dev/null 2>&1 || true
}
remove_quarantine "$APP_PATH"
for zip in "$SCRIPT_DIR"/*.zip; do
    [ -f "$zip" ] && remove_quarantine "$zip"
done
echo "Quarantine attribute removed — the app will open without the security warning."

# --- replace the existing app -------------------------------------------------
if pgrep -x "Signature2Contact" >/dev/null 2>&1; then
    echo "Quitting the running Signature2Contact …"
    osascript -e 'tell application "Signature2Contact" to quit' >/dev/null 2>&1 || true
    sleep 1
fi

echo "Installing $APP_NAME to $DEST_DIR …"
rm -rf "$DEST_DIR/$APP_NAME"
if command -v ditto >/dev/null 2>&1; then
    ditto "$APP_PATH" "$DEST_DIR/$APP_NAME" || { echo "Error: could not copy the app to $DEST_DIR"; exit 1; }
else
    cp -R "$APP_PATH" "$DEST_DIR/$APP_NAME" || { echo "Error: could not copy the app to $DEST_DIR"; exit 1; }
fi

# --- first-run note -----------------------------------------------------------
echo
echo "Note: on first launch, enter your Mistral or OpenAI API key in the app."
echo "It is stored only in the macOS Keychain, never in the app in plain text."

# --- launch the new version ---------------------------------------------------
if [ "$LAUNCH" -eq 1 ]; then
    echo
    echo "Launching Signature2Contact …"
    open "$DEST_DIR/$APP_NAME"
else
    echo
    echo "Installed to $DEST_DIR/$APP_NAME (not launched because of --no-launch)."
fi

echo "Done."
