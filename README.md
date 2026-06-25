# freepbx-click2dial

Systemweiter `tel:`-Link-Handler für Linux (KDE/GNOME/XDG), der Anrufe über eine
FreePBX/Asterisk-Instanz per AMI (`Originate`) auslöst, statt KDE Connect oder
ein anderes Gerät zu fragen.

Workflow: Klick auf einen `tel:`-Link → Eingabedialog für deine Nebenstelle →
Asterisk ruft dich an → nach Abheben wird automatisch zur Zielnummer verbunden.

## Voraussetzungen

- `kdialog` (für die Eingabe-/Fehlerdialoge; unter GNOME alternativ `zenity`
  und die entsprechenden Aufrufe im Skript anpassen)
- Bash mit `/dev/tcp`-Unterstützung (Standard bei den meisten Distros)
- Ein AMI-User in FreePBX: **Settings → Asterisk Manager Users**
  - `read`/`write` mindestens auf `call,originate`
- Wissen, ob deine Extensions `PJSIP` oder `chan_sip` nutzen
  (FreePBX → Applications → Extensions → Spalte "Device")

## Installation

```bash
git clone <repo-url> freepbx-click2dial
cd freepbx-click2dial
./install.sh
```

Das Install-Skript:
- kopiert `freepbx-dial.sh` nach `~/.local/bin/`
- registriert die `.desktop`-Datei als Handler für `x-scheme-handler/tel`
- legt `~/.config/freepbx-click2dial.conf` aus der Beispiel-Config an

Danach `~/.config/freepbx-click2dial.conf` mit deinen echten AMI-Zugangsdaten
befüllen.

Falls `~/.local/bin` noch nicht in deinem `PATH` ist:

```bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
```

## Konfiguration

Alle Optionen lassen sich entweder über `~/.config/freepbx-click2dial.conf`
oder per Umgebungsvariable setzen (siehe `config.example.conf` für die
vollständige Liste: Host, Port, AMI-User/-Passwort, Context, Channel-Tech,
Timeout, Standard-Nebenstelle).

## Sicherheitshinweis

AMI-Login läuft hier per Klartext-TCP. Nur in einem vertrauenswürdigen Netz
(z. B. über WireGuard-Tunnel) oder mit IP-Beschränkung in `manager.conf`
verwenden. AMI nicht offen ins Internet exponieren.

## Troubleshooting & Betrieb

Siehe [USAGE.md](USAGE.md) für PJSIP/SIP-Unterschiede, AMI-Fehlermeldungen,
Rechte-Setup und Deinstallation per `--uninstall`.

## Test ohne Desktop-Integration

```bash
./bin/freepbx-dial.sh "tel:+4915258958900"
```

## Deinstallation

```bash
rm ~/.local/bin/freepbx-dial.sh
rm ~/.local/share/applications/freepbx-dial.desktop
update-desktop-database ~/.local/share/applications
```

(Den ursprünglichen `tel:`-Handler, z. B. KDE Connect, danach wieder per
`xdg-mime default <dein-handler>.desktop x-scheme-handler/tel` setzen.)
