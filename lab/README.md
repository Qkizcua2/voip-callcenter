# Lab guide — Call Center on Asterisk

Files in this folder are the definitive configuration used by the practical demonstration
(section 4 of the project website). They are ready to copy into the Ubuntu VM.

## 1. Install the server (inside the Ubuntu VM)

```bash
sudo apt update
sudo apt install asterisk asterisk-core-sounds-en espeak-ng sox sip-tester tshark
sudo systemctl status asterisk
```

> **Note:** the package is `asterisk-core-sounds-en`, **not** `asterisk-sounds-en`.
> It provides `hello-world`, `invalid`, `agent-loginok`, `agent-loggedoff`, etc.

### Network: NAT + Host-Only

The VM uses **two adapters**:

| Adapter | Attached to | Address | Purpose |
|---|---|---|---|
| Adapter 1 | NAT | 10.0.2.15 (enp0s3) | Internet access (`apt install`) |
| Adapter 2 | Host-Only Adapter | 192.168.56.100 (enp0s8) | SIP signalling with the Windows host |

A **Bridged Adapter is not used**, because the only available Internet connection on this
machine is USB tethering from a phone, which cannot be bridged. `192.168.56.100` is therefore
the SIP domain used everywhere in this project.

Take a snapshot after a clean install.

## 2. Install the configuration

Find the VM address (`ip addr show`, interface `enp0s8` → `192.168.56.100`), then copy the files:

```bash
sudo cp ~/lab/pjsip.conf ~/lab/extensions.conf ~/lab/queues.conf ~/lab/voicemail.conf /etc/asterisk/
sudo chown asterisk:asterisk /etc/asterisk/{pjsip,extensions,queues,voicemail}.conf
sudo asterisk -rx "core reload"
sudo asterisk -rx "pjsip reload"
sudo asterisk -rx "queue reload all"
```

## 3. Generate the IVR recordings

The sound directory on Debian/Ubuntu Asterisk is **`/usr/share/asterisk/sounds/en/`**
(check it with `asterisk -rx "core show settings" | grep astdatadir`), *not*
`/var/lib/asterisk/sounds/en/`.

```bash
espeak-ng -w /tmp/welcome.wav -s 135 \
  "Welcome to the VoIP call center. Press 1 for Sales, 2 for Technical Support, or 0 for the operator."
sox /tmp/welcome.wav -r 8000 -c 1 -b 16 /tmp/cc-welcome.wav
sox /tmp/cc-welcome.wav /tmp/cc-welcome.gsm
sudo cp /tmp/cc-welcome.wav /tmp/cc-welcome.gsm /usr/share/asterisk/sounds/en/
sudo chown asterisk:asterisk /usr/share/asterisk/sounds/en/cc-welcome.*
```

Repeat for `cc-you-are-next`, `cc-please-hold` and `cc-no-agent-available`.
Verify they are visible to Asterisk:

```bash
sudo asterisk -rx "core show sounds" | grep cc-
```

Take a second snapshot here ("configured call center").

## 4. Linphone (Windows host)

| Account | Username | Password | Domain |
|---|---|---|---|
| Caller | 1000 | Secret1000! | 192.168.56.100 |
| Agent 1 | 2001 | Secret2001! | 192.168.56.100 |
| Agent 2 | 2002 | Secret2002! | 192.168.56.100 |

Transport: UDP 5060, codec PCMU/ulaw.

> **Realm:** Asterisk challenges with `realm="asterisk"`, so the account's *realm* field must be
> `asterisk`. Leaving it as `*` makes Linphone answer the 401 with no usable credential
> (`fill_auth_info(): no auth info found`).

Verify with:

```bash
sudo asterisk -rx "pjsip show contacts"
sudo asterisk -rx "queue show"
```

### AoR naming gotcha

The AOR object id must be **exactly the SIP username** (`1000`, `2001`, `2002`), because the
registrar resolves it from the user part of the `To:` header (RFC 3261). Naming it `aor-1000`
yields `404 Not Found — AOR '' not found` for every REGISTER. Asterisk accepts a repeated
section name as long as `type=` differs, which is why `[1000]` appears twice in `pjsip.conf`.

## 5. Run the demo

1. Caller 1000 dials `500` → IVR welcome prompt (`cc-welcome`).
2. Press `1` → sales queue (agents 2001 and 2002 ring with `ringall`).
3. Press `2` → support queue (agent 2002 only).
4. Agent answers → bridge; check `core show channels`.
5. Hang up → check `tail /var/log/asterisk/cdr-csv/Master.csv`.
6. Optional: agents dial `*89` to log out, then call again → timeout → voicemail
   (shorten `Queue()` timeout from 120 to 20 seconds for the demo).

## 6. Capture traffic

```bash
sudo tshark -i enp0s8 -w /tmp/callcenter.pcap \
  -f "port 5060 or (udp portrange 20000-30000)"
```

`enp0s8` is the host-only interface carrying the SIP traffic from Windows; use `-i any` to
capture on every interface at once.

In Wireshark use the display filter `sip || rtp`.
Telephony → RTP Streams can play back the recorded call.

## 7. Generate load with SIPp

```bash
sipp -sn uac 192.168.56.100 -s 500 -au 1000 -ap 'Secret1000!' \
     -r 2 -rp 3000 -l 5 -m 10 -d 20000 -aa
```

While it runs: `queue show sales`. Afterwards: inspect the CDR file.
