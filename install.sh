#!/bin/bash
# install.sh — installiert/deinstalliert den tel:-Handler für den aktuellen User
#
# Usage:
#   ./install.sh              Installation (Standard)
#   ./install.sh --uninstall  Entfernt den Handler wieder
#   ./install.sh --dry-run    Zeigt nur an, was getan würde
#   ./install.sh --help       Hilfe anzeigen

set -euo pipefail

LOG_FILE="/tmp/freepbx-click2dail-setup.log"
exec > >(tee -a "$LOG_FILE") 2>&1
echo "=== $(date '+%Y-%m-%d %H:%M:%S') install.sh $* ==="

BIN_DIR="$HOME/.local/bin"
APP_DIR="$HOME/.local/share/applications"
CONFIG_DIR="$HOME/.config"
CONFIG_FILE="$CONFIG_DIR/freepbx-click2dial.conf"
PREVIOUS_HANDLER_FILE="$CONFIG_DIR/freepbx-click2dial.previous-handler"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

MODE="install"
DRY_RUN=0

for arg in "$@"; do
    case "$arg" in
        --uninstall) MODE="uninstall" ;;
        --dry-run) DRY_RUN=1 ;;
        --help|-h)
            sed -n '2,8p' "$0"
            exit 0
            ;;
        *)
            echo "Unbekannte Option: $arg" >&2
            exit 1
            ;;
    esac
done

run() {
    if [ "$DRY_RUN" -eq 1 ]; then
        echo "[dry-run] $*"
    else
        "$@"
    fi
}

check_dependencies() {
    local missing=()
    for cmd in zenity xdg-mime update-desktop-database; do
        command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
    done
    if [ "${#missing[@]}" -gt 0 ]; then
        echo "Fehlende Abhängigkeiten: ${missing[*]}" >&2
        echo "Installiere sie z. B. mit: sudo apt install zenity xdg-utils desktop-file-utils" >&2
        exit 1
    fi
    if [ -z "${BASH_VERSION:-}" ]; then
        echo "Dieses Skript benötigt Bash." >&2
        exit 1
    fi
}

do_uninstall() {
    run rm -f "$BIN_DIR/freepbx-dial.sh"
    run rm -f "$APP_DIR/freepbx-dial.desktop"
    run update-desktop-database "$APP_DIR" 2>/dev/null || true

    if [ -f "$PREVIOUS_HANDLER_FILE" ]; then
        PREV=$(cat "$PREVIOUS_HANDLER_FILE")
        echo "Stelle vorherigen tel:-Handler wieder her: $PREV"
        run xdg-mime default "$PREV" x-scheme-handler/tel
        run rm -f "$PREVIOUS_HANDLER_FILE"
    else
        echo "Kein vorheriger Handler gesichert — tel:-Zuordnung bleibt ggf. ungesetzt."
        echo "Manuell setzen mit: xdg-mime default <handler>.desktop x-scheme-handler/tel"
    fi

    echo
    echo "Hinweis: $CONFIG_FILE wurde NICHT gelöscht (enthält ggf. Zugangsdaten)."
    echo "Falls gewünscht, manuell entfernen: rm $CONFIG_FILE"
}

do_install() {
    check_dependencies

    if [ -f "$BIN_DIR/freepbx-dial.sh" ]; then
        echo "Vorherige Installation gefunden — deinstalliere zuerst..."
        do_uninstall
        echo
    fi

    run mkdir -p "$BIN_DIR" "$APP_DIR"

    run cp bin/freepbx-dial.sh "$BIN_DIR/freepbx-dial.sh"
    run chmod +x "$BIN_DIR/freepbx-dial.sh"

    run cp desktop/freepbx-dial.desktop "$APP_DIR/freepbx-dial.desktop"

    if [ ! -f "$CONFIG_FILE" ]; then
        run mkdir -p "$CONFIG_DIR"
        run cp config.example.conf "$CONFIG_FILE"
        echo "Beispiel-Config angelegt: $CONFIG_FILE — bitte mit echten AMI-Zugangsdaten befüllen!"
    else
        echo "Vorhandene Config gefunden, wird nicht überschrieben: $CONFIG_FILE"
    fi

    # bisherigen tel:-Handler merken, damit --uninstall ihn wiederherstellen kann
    if [ "$DRY_RUN" -eq 0 ]; then
        CURRENT=$(xdg-mime query default x-scheme-handler/tel 2>/dev/null || true)
        if [ -n "$CURRENT" ] && [ "$CURRENT" != "freepbx-dial.desktop" ] && [ ! -f "$PREVIOUS_HANDLER_FILE" ]; then
            echo "$CURRENT" > "$PREVIOUS_HANDLER_FILE"
            echo "Bisherigen Handler gesichert: $CURRENT (wird bei --uninstall wiederhergestellt)"
        fi
    fi

    run update-desktop-database "$APP_DIR"
    run xdg-mime default freepbx-dial.desktop x-scheme-handler/tel

    case ":$PATH:" in
        *":$BIN_DIR:"*) ;;
        *)
            echo
            echo "WARNUNG: $BIN_DIR ist nicht in deinem PATH."
            echo 'Füge hinzu:  echo '"'"'export PATH="$HOME/.local/bin:$PATH"'"'"' >> ~/.bashrc'
            ;;
    esac

    echo
    echo "Installation abgeschlossen. tel:-Links werden jetzt über FreePBX geroutet."
    echo "Test:  $BIN_DIR/freepbx-dial.sh \"tel:+4915258958900\""
}

case "$MODE" in
    install) do_install ;;
    uninstall) do_uninstall ;;
esac
