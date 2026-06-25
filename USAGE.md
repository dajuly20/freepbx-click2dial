# USAGE.md — Betrieb & Troubleshooting

## Normale Nutzung

Klick auf einen `tel:`-Link irgendwo im System (Browser, KDE-Connect-Benachrichtigung,
PDF, E-Mail-Client) → Eingabedialog für Nebenstelle → Asterisk ruft die Nebenstelle
an → nach Abheben automatische Verbindung zur Zielnummer.

## Manuelle Tests

```bash
# Direkter Aufruf ohne Desktop-Integration
~/.local/bin/freepbx-dial.sh "tel:+4915258958900"

# Prüfen, welcher Handler aktuell für tel: registriert ist
xdg-mime query default x-scheme-handler/tel

# AMI-Verbindung isoliert testen (ohne das Skript)
telnet pbx.local 5038
# dann manuell:
# Action: Login
# Username: dein_ami_user
# Secret: dein_passwort
# (Leerzeile zum Abschließen)
```

## Channel-Tech: PJSIP vs. SIP

Der häufigste Einzelfehler: `Channel: SIP/$EXT` funktioniert nicht mehr,
wenn die Extension in FreePBX auf PJSIP läuft (Standard seit FreePBX 14+).

Prüfen: **FreePBX → Applications → Extensions** → Spalte "Device" zeigt
`PJSIP` oder `chan_sip`. Entsprechend `FREEPBX_CHANNEL_TECH` in der Config
setzen.

Schnelltest direkt auf der Asterisk-CLI:
```
asterisk -rx "pjsip show endpoints"
# oder bei altem chan_sip:
asterisk -rx "sip show peers"
```

## Asterisk-Fehlermeldungen verstehen

Das Skript gibt bei `Response: Error` die `Message:`-Zeile von Asterisk weiter.
Typische Ursachen:

| Meldung (sinngemäß)              | Ursache                                                  |
|-----------------------------------|-----------------------------------------------------------|
| `No such channel`                 | Nebenstelle existiert nicht oder falscher Channel-Tech    |
| `Unable to find extension`        | Zielnummer passt zu keinem Dialplan-Pattern im `from-internal`-Context |
| `Permission denied` / Login schlägt fehl | AMI-User fehlt `originate`-Recht oder falsches Passwort |
| Keine Antwort / Timeout           | Firewall blockiert Port 5038, oder `manager.conf` lässt deine IP nicht durch |

## AMI-User-Rechte prüfen

In FreePBX unter **Settings → Asterisk Manager Users** muss der verwendete
User mindestens folgende Permissions haben:

```
read = call,originate
write = call,originate
```

Direkt in `manager.conf` (falls du es per Hand pflegst):

```ini
[dein_ami_user]
secret = dein_passwort
deny = 0.0.0.0/0.0.0.0
permit = <deine-IP-oder-Subnetz>/255.255.255.255
read = call,originate
write = call,originate
```

## Netzwerk / WireGuard

Wenn dein Client nicht im selben LAN wie die PBX steht (z. B. unterwegs),
muss die AMI-Verbindung über den WireGuard-Tunnel laufen. Den `FREEPBX_AMI_HOST`
entsprechend auf die Tunnel-IP der PBX setzen, **nicht** AMI direkt ins
öffentliche Internet exponieren.

## Häufige Stolperfallen

- **Falscher Dialplan-Context**: `from-internal` ist der FreePBX-Standardcontext
  für interne Extensions inkl. Amtsholung. Falls du einen abweichenden
  Outbound-Route-Context nutzt, in der Config anpassen.
- **Async vs. Sync Originate**: Das Skript nutzt `Async: true`, damit der
  Dialog nicht blockiert. Falls du stattdessen synchron auf das Call-Ende
  warten willst (z. B. für Logging), `Async` entfernen — dann läuft der
  Originate-Call aber blockierend im Skript.
- **kdialog fehlt unter GNOME**: Alle `kdialog`-Aufrufe in `bin/freepbx-dial.sh`
  durch `zenity --entry` / `zenity --error` ersetzen.

## Deinstallation

```bash
./install.sh --uninstall
```

Stellt automatisch den vorher registrierten `tel:`-Handler wieder her, falls
beim Install einer gesichert wurde. Die Config-Datei mit den Zugangsdaten
bleibt erhalten und muss bei Bedarf manuell gelöscht werden.
