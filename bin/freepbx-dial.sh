#!/bin/bash
# freepbx-dial.sh
# Click-to-Call Handler für tel:-Links via FreePBX AMI

set -euo pipefail

# --- Argumente parsen --------------------------------------------------
VERBOSE=0
ARGS=()
for arg in "$@"; do
    case "$arg" in
        -v|--verbose) VERBOSE=1 ;;
        *) ARGS+=("$arg") ;;
    esac
done
set -- "${ARGS[@]+"${ARGS[@]}"}"

log() { [ "$VERBOSE" -eq 1 ] && echo "$1"; }

# --- Konfiguration -----------------------------------------------------
# Werte hier eintragen oder per Umgebungsvariablen / Config-Datei überschreiben.
AMI_HOST="${FREEPBX_AMI_HOST:-pbx.local}"
AMI_PORT="${FREEPBX_AMI_PORT:-5038}"
AMI_USER="${FREEPBX_AMI_USER:-dein_ami_user}"
AMI_PASS="${FREEPBX_AMI_PASS:-dein_passwort}"
CONTEXT="${FREEPBX_CONTEXT:-from-internal}"
CHANNEL_TECH="${FREEPBX_CHANNEL_TECH:-PJSIP}"   # PJSIP oder SIP, je nach FreePBX-Setup
TIMEOUT_MS="${FREEPBX_TIMEOUT_MS:-30000}"
DEFAULT_EXT="${FREEPBX_DEFAULT_EXT:-200}"

# Optionale .env-Datei zum Überschreiben der obigen Werte
ENV_FILE="${HOME}/.config/freepbx-click2dial/.env"
if [ -f "$ENV_FILE" ]; then
    log "Lade Konfiguration aus: $ENV_FILE"
    source "$ENV_FILE"
else
    log "Keine .env gefunden ($ENV_FILE), nutze Standardwerte / Umgebungsvariablen"
fi
# -------------------------------------------------------------------------

dialog_error()  { zenity --error --title="FreePBX Click2Dial" --text="$1" 2>/dev/null; }
dialog_input()  { zenity --entry --title="FreePBX Click2Dial" --text="$1" --entry-text="$2" 2>/dev/null; }
dialog_notify() { notify-send --expire-time=$(( $2 * 1000 )) "FreePBX Click2Dial" "$1" 2>/dev/null || zenity --info --title="FreePBX Click2Dial" --text="$1" 2>/dev/null; }

URI="${1:-}"
if [ -z "$URI" ]; then
    dialog_error "Keine Nummer übergeben."
    exit 1
fi

NUMBER=$(echo "$URI" | sed -E 's/^tel://; s/[^0-9+]//g')
if [ -z "$NUMBER" ]; then
    dialog_error "Konnte keine gültige Nummer aus '$URI' extrahieren."
    exit 1
fi

EXT=$(dialog_input "Nebenstelle eingeben, um $NUMBER anzurufen:" "$DEFAULT_EXT")
[ -z "$EXT" ] && exit 0

if ! [[ "$EXT" =~ ^[0-9]+$ ]]; then
    dialog_error "Ungültige Nebenstelle: $EXT"
    exit 1
fi

# Verbindung aufbauen
exec 4<>/dev/tcp/"$AMI_HOST"/"$AMI_PORT" || {
    dialog_error "Keine Verbindung zu $AMI_HOST:$AMI_PORT möglich."
    exit 1
}

ACTIONID="dial-$(date +%s)-$$"

send() { printf '%s\r\n' "$1" >&4; }

send "Action: Login"
send "Username: $AMI_USER"
send "Secret: $AMI_PASS"
send "Events: off"
send ""

# Login-Antwort lesen (mit Timeout)
LOGIN_OK=0
while IFS= read -r -t 5 line <&4; do
    [[ "$line" == "Response: Success"* ]] && LOGIN_OK=1
    [[ -z "${line//$'\r'/}" ]] && break
done

if [ "$LOGIN_OK" -ne 1 ]; then
    dialog_error "AMI-Login fehlgeschlagen. Prüfe Zugangsdaten / manager.conf."
    exec 4<&-
    exit 1
fi

send "Action: Originate"
send "ActionID: $ACTIONID"
send "Channel: ${CHANNEL_TECH}/$EXT"
send "Context: $CONTEXT"
send "Exten: $NUMBER"
send "Priority: 1"
send "CallerID: ClickToCall <$EXT>"
send "Timeout: $TIMEOUT_MS"
send "Async: true"
send ""

# Originate-Antwort einlesen (mit Timeout)
ORIGINATE_RESULT=""
MSG=""
while IFS= read -r -t 8 line <&4; do
    case "$line" in
        "Response: Success"*) ORIGINATE_RESULT="ok" ;;
        "Response: Error"*) ORIGINATE_RESULT="error" ;;
        "Message: "*) MSG="${line#Message: }" ;;
    esac
    [[ -z "${line//$'\r'/}" ]] && [ -n "$ORIGINATE_RESULT" ] && break
done

send "Action: Logoff"
send ""
exec 4<&-

case "$ORIGINATE_RESULT" in
    ok)
        dialog_notify "Anruf wird aufgebaut: NSt $EXT → $NUMBER" 4
        ;;
    error)
        dialog_error "Originate fehlgeschlagen: ${MSG:-unbekannter Fehler}"
        exit 1
        ;;
    *)
        dialog_error "Keine Antwort von Asterisk erhalten (Timeout)."
        exit 1
        ;;
esac
