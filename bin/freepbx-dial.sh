#!/bin/bash
# freepbx-dial.sh
# Click-to-Call Handler für tel:-Links via FreePBX AMI

set -euo pipefail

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

# Optionale lokale Config-Datei zum Überschreiben der obigen Werte
CONFIG_FILE="${HOME}/.config/freepbx-click2dial.conf"
[ -f "$CONFIG_FILE" ] && source "$CONFIG_FILE"
# -------------------------------------------------------------------------

URI="${1:-}"
if [ -z "$URI" ]; then
    kdialog --error "Keine Nummer übergeben."
    exit 1
fi

NUMBER=$(echo "$URI" | sed -E 's/^tel://; s/[^0-9+]//g')
if [ -z "$NUMBER" ]; then
    kdialog --error "Konnte keine gültige Nummer aus '$URI' extrahieren."
    exit 1
fi

EXT=$(kdialog --inputbox "Nebenstelle eingeben, um $NUMBER anzurufen:" "$DEFAULT_EXT")
[ -z "$EXT" ] && exit 0

if ! [[ "$EXT" =~ ^[0-9]+$ ]]; then
    kdialog --error "Ungültige Nebenstelle: $EXT"
    exit 1
fi

# Verbindung aufbauen
exec 4<>/dev/tcp/"$AMI_HOST"/"$AMI_PORT" || {
    kdialog --error "Keine Verbindung zu $AMI_HOST:$AMI_PORT möglich."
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
    kdialog --error "AMI-Login fehlgeschlagen. Prüfe Zugangsdaten / manager.conf."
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
        kdialog --passivepopup "Anruf wird aufgebaut: NSt $EXT → $NUMBER" 4
        ;;
    error)
        kdialog --error "Originate fehlgeschlagen: ${MSG:-unbekannter Fehler}"
        exit 1
        ;;
    *)
        kdialog --error "Keine Antwort von Asterisk erhalten (Timeout)."
        exit 1
        ;;
esac
