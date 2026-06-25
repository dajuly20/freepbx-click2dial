#!/bin/bash
# install.sh — installiert den tel:-Handler für den aktuellen User
set -euo pipefail

BIN_DIR="$HOME/.local/bin"
APP_DIR="$HOME/.local/share/applications"
CONFIG_DIR="$HOME/.config"

mkdir -p "$BIN_DIR" "$APP_DIR"

cp bin/freepbx-dial.sh "$BIN_DIR/freepbx-dial.sh"
chmod +x "$BIN_DIR/freepbx-dial.sh"

cp desktop/freepbx-dial.desktop "$APP_DIR/freepbx-dial.desktop"

if [ ! -f "$CONFIG_DIR/freepbx-click2dial.conf" ]; then
    cp config.example.conf "$CONFIG_DIR/freepbx-click2dial.conf"
    echo "Beispiel-Config angelegt: $CONFIG_DIR/freepbx-click2dial.conf — bitte anpassen!"
fi

update-desktop-database "$APP_DIR" 2>/dev/null || true
xdg-mime default freepbx-dial.desktop x-scheme-handler/tel

echo "Installiert. tel:-Links werden jetzt über FreePBX geroutet."
echo "Stelle sicher, dass $BIN_DIR in deinem PATH liegt."
