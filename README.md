# freepbx-click2dial

Systemweiter `tel:`-Link-Handler für Linux (KDE/GNOME/XDG), der Anrufe über eine
FreePBX/Asterisk-Instanz per AMI (`Originate`) auslöst, statt KDE Connect oder
ein anderes Gerät zu fragen.

Workflow: Klick auf einen `tel:`-Link → Eingabedialog für deine Nebenstelle →
Asterisk ruft dich an → nach Abheben wird automatisch zur Zielnummer verbunden.

## Voraussetzungen

- `zenity` (für Eingabe-/Fehlerdialoge; `sudo apt install zenity`)
- Bash mit `/dev/tcp`-Unterstützung (Standard bei den meisten Distros)
- Ein AMI-User in FreePBX (siehe unten)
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

## AMI-User in FreePBX anlegen

### FreePBX 15 und älter (GUI)

**Admin → Asterisk Manager Interface → Add Manager**

1. Felder ausfüllen:
   - **Username** — z. B. `click2dial`
   - **Password** — sicheres Passwort
   - **Deny** — `0.0.0.0/0.0.0.0`
   - **Permit** — `127.0.0.1/255.255.255.255` (oder dein LAN-Bereich)
2. Berechtigung **Originate** aktivieren
3. **Submit** → **Apply Config**

### FreePBX 16+ (Configdatei)

Ab Version 16 gibt es keine GUI für AMI-User mehr. User werden per Datei angelegt:

```bash
sudo nano /etc/asterisk/manager.d/click2dial.conf
```

Inhalt:

```ini
[click2dial]
secret = sicheresPasswort
deny = 0.0.0.0/0.0.0.0
permit = 127.0.0.1/255.255.255.255
read = system
write = originate
```

Danach Asterisk neu laden:

```bash
sudo asterisk -rx "manager reload"
```

Zugangsdaten danach in `~/.config/freepbx-click2dial.conf` eintragen:

```ini
FREEPBX_AMI_USER=click2dial
FREEPBX_AMI_PASS=yourpassword
FREEPBX_AMI_HOST=pbx.local   # IP oder Hostname deiner FreePBX
```

### AMI von außen erreichbar machen (ab FreePBX 16)

Ab Version 16 lauscht AMI standardmäßig nur auf `127.0.0.1:5038` und ist damit
vom Desktop-PC aus nicht direkt erreichbar. Zwei Optionen:

**Option A — AMI auf LAN-Interface öffnen:**

Per SSH auf dem FreePBX-Server `/etc/asterisk/manager.conf` bearbeiten:

```bash
sudo nano /etc/asterisk/manager.conf
```

`bindaddr` von `127.0.0.1` auf `0.0.0.0` ändern:

```ini
[general]
enabled = yes
port = 5038
bindaddr = 0.0.0.0
```

Danach neu laden:

```bash
fwconsole reload
```

Prüfen ob die Einstellung aktiv ist:

```bash
asterisk -rx "manager show settings"
# TCP Bindaddress: 0.0.0.0:5038
```

Den **Permit**-Wert des AMI-Users auf den LAN-Bereich einschränken
(z. B. `192.168.188.0/255.255.255.0`), damit AMI nicht offen im Netz hängt.

**Option B — SSH-Tunnel (sicherer, kein AMI-Exposure):**
```bash
ssh -L 5038:127.0.0.1:5038 user@pbx.local
```
Dann in der Config `FREEPBX_AMI_HOST=127.0.0.1` setzen. Der Tunnel muss
aktiv sein, solange Click-to-Call genutzt wird.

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
./install.sh --uninstall
```

Entfernt den Handler und stellt den vorherigen `tel:`-Handler automatisch wieder her.
Die Config-Datei `~/.config/freepbx-click2dial.conf` bleibt erhalten (enthält Zugangsdaten).
