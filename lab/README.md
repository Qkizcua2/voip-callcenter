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

For local-storage voicemail, edit `/etc/asterisk/modules.conf` under `[modules]`
and add the following without replacing unrelated module settings:

```ini
noload => app_voicemail_imap.so
noload => app_voicemail_odbc.so
```

With no active calls, restart Asterisk and check the actual registered application:

```bash
sudo systemctl restart asterisk
sudo asterisk -rx 'core show application VoiceMail'
sudo asterisk -rx 'voicemail show users for voip'
```

In this VM the alternative voicemail modules failed to load and left the
local-storage application's names unregistered, although `module show` reported
the local module Running. The actual registered application is `VoiceMail`.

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

Run `sudo bash run_demo.sh` from a terminal inside the VM for an interactive
observer that saves contacts, live bridge channels and the new queue/CDR rows.
It asks you to place and answer calls in Linphone; it does not automate the UI.

1. Caller 1000 dials `500` → IVR welcome prompt (`cc-welcome`).
2. Press `1` → sales queue (agents 2001 and 2002 ring with `ringall`).
3. Press `2` → support queue (agent 2002 only).
4. Agent answers → bridge; check `core show channels`.
5. Hang up → check `tail /var/log/asterisk/cdr-csv/Master.csv`.
6. Optional: if testing dynamic membership, first comment out the static member
   lines in `queues.conf`, reload queues, and use `*88`/`*89` to join/leave Sales.
   This path was validated with four authenticated SIP calls, including repeated
   login/logout. Run `sudo bash run_dynamic_agents.sh` for the same membership test.
   A queue timeout alone does not prove that a voicemail recording was saved.
7. For the separately validated fallback, run `sudo bash run_voicemail_probe.sh`.
   This temporarily pauses both Sales members, calls the normal IVR, streams a
   synthetic 440 Hz tone and waits 180 seconds before hanging up. It restores
   member pause states to unpaused on exit and refuses to run if members were
   already paused. The result directory includes the new message metadata and WAV.
   Do not run it during a demo or other calls; it changes queue availability.

## 6. Capture traffic

```bash
sudo tshark -i enp0s8 -w /tmp/callcenter.pcap \
  -f "port 5060 or (udp portrange 10000-20000)"
```

`enp0s8` is the host-only interface carrying the SIP traffic from Windows; use `-i any` to
capture on every interface at once.

In Wireshark use the display filter `sip || rtp`.
Telephony → RTP Streams can play back the recorded call.

For traffic between SIPp and Asterisk **inside the same VM**, the route to the
VM's own address uses loopback. `enp0s8` alone does not capture those exchanges.
`sudo bash run_media_probe.sh` runs a separate ten-second IVR audio echo probe
with capture on `lo`, UDP signalling port 5063 and media port 6200. It ends before
the normal menu timeout enters the queue. Run it separately from the load test.
The probe uses SIPp `-rtp_echo`: received audio is returned to Asterisk. This is
synthetic IVR echo on one VM, not a human conversation or a WAN quality test.
Its directory contains the PCAP, SIP sequence, RTP stream statistics and exit code.

## 7. Generate load with SIPp

The dedicated `sipp-test` endpoint has no digest auth and is identified by the
VM's own IP (`192.168.56.100`). The softphone endpoints still require credentials.
This exception is local-lab-only; do not broaden the IP match.

From the directory containing `load_uac.xml` and `run_loadtest.sh`:

```bash
sudo bash run_loadtest.sh 1 1    # first validate one complete call
sudo bash run_loadtest.sh 10 5  # ten calls, maximum five concurrent
```

The script requests two calls per **three** seconds, not two per second. It keeps
each run's logs in a separate `results-*` directory. It records the SIPp exit code,
new queue/CDR rows and a per-call JSON summary. Do not mix the run with other calls.
Copy that directory to the host after each run; it is the evidence, not just the
terminal summary.

The revised scenario handles Asterisk re-INVITEs and remote BYE requests. Its
145-second **idle receive timeout** restarts after a re-INVITE; it is not a fixed
total call duration and `-d` does not control it. The wrapper caps a run at 420
seconds. It is signalling-only and does not transmit caller audio.

The initial ten-call run used an earlier pause-based scenario and failed nine
SIPp calls. Its real queue outcomes and limitations are retained in
`MEASUREMENTS.md`. The final run completed ten scripted calls with exit code 0,
handling eight re-INVITEs and ten remote BYEs. A SIPp success
does not imply agent service: use CONNECT events for that count. Retried agent
dials produce additional CDR rows and must not be counted as new callers.

While it runs: `sudo asterisk -rx 'queue show sales'`. The helper script needs
root access to the Asterisk socket and log files but contains no SSH password.

## 8. Dynamic agent membership test

Install the corrected `extensions.conf` first: PJSIP uses `CHANNEL(endpoint)`,
not the older `CHANNEL(peername)`, to derive `PJSIP/2001`. With no active calls
or simultaneous configuration edits, run:

```bash
sudo bash run_dynamic_agents.sh
```

The helper saves queues.conf, temporarily disables only the static Sales members,
and places four real SIP calls as authenticated endpoint 2001 using
`agent_control.xml`. It checks ADDED → MEMBERALREADY → REMOVED → NOTINQUEUE
against the queue snapshots and application logs, and restores the original
static queue in its exit handler. The existing Support member is unchanged.
It refuses to start if active PJSIP calls or existing dynamic Sales members are
present. The default password is the published lab password; for a different
password, pass `AGENT_PASSWORD` to the root process without putting it in the XML.

The caller binds to 127.0.0.1:5064, deliberately avoiding the source-IP match
for the digest-free load generator. Authentication uses an explicit second
INVITE with `[authentication]`; `auth="true"` on the 401 receive only stores
the challenge and does not automatically send that INVITE. The result directory
retains all four SIPp outputs, queue membership snapshots, CDR and status logs.
