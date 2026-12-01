# Recorded measurements — 1 December 2026

## Scope and evidence

The host retains copies of queue_log, Master.csv, load_out.txt, load_err.txt and
load_sampler.log in `lab-evidence/`, outside the public website repository.
The CSV distributed here is a transcription of the ten distinct queue call IDs
in the load run. It contains queue outcomes, not SIPp pass/fail results.

Manual observation window: queue_log lines 10–77 in that saved copy, containing
nine ENTERQUEUE events. The later single-call SIPp diagnostic at lines 79–82 is
excluded. The initial failed load window starts at line 83, from Unix timestamp
1796145651 to 1796145924. Its outcomes are retained in `initial-load-results.csv`.
The final successful load is a separate window described below and distributed
in `load-results.csv` and `evidence/load-*`.

## Manual calls

- 9 queue entries, 3 CONNECT, 5 EXITWITHTIMEOUT, 1 ABANDON.
- Connected waits: 12, 2, 4 seconds; mean 6 seconds.
- Timeout waits: 123, 120, 120, 120, 120 seconds.
- Abandonment wait: 69 seconds.
- Mean wait until connection or exit across all nine entries: 76.67 seconds.
- Maximum distinct waiting callers across the observed events: 1.

## Initial load run: mixed queue outcomes, failed SIPp validation

Command: `sipp 192.168.56.100 -sf load_uac.xml -s 500 -r 2 -rp 3000 -l 5 -m 10 -d 145000`

- SIPp: 10 initial INVITEs, 10 initial 200 responses, 10 ACKs.
- SIPp exit code 1: 1 successful scripted call and 9 failed scripted calls.
- Four unexpected re-INVITEs on agent connection and five unexpected remote BYEs
  caused those aborts. The error log also contains a final epoll warning.
- Asterisk: 10 queue entries, 4 CONNECT, 6 EXITWITHTIMEOUT, 0 ABANDON.
- Connected waits: 6, 69, 119, 90 seconds; mean 71 seconds.
- Timeout waits: 120, 120, 129, 121, 120, 121 seconds.
- Mean wait until connection or timeout across all ten entries: 101.5 seconds.
- Four COMPLETEAGENT events, each with a recorded 31-second talk time. These
  durations occurred during a failed test scenario and are not quality evidence.

Maximum distinct waiting callers: **5**, reconstructed by adding the unique queue
call ID on ENTERQUEUE and removing it on CONNECT or EXITWITHTIMEOUT. Events are
processed in log order, including events with equal timestamps. The sampler's
value of 6 counts channels executing Queue, including a connected caller, and
must not be used as the number of people waiting.

CDR rows are not unique generated calls: retries create additional records.
In this window 62 matching CDR rows comprised 10 ANSWERED and 52 NO ANSWER rows;
this does not mean 62 generated calls or 10 agent connections.

These observations demonstrate recorded queue behaviour during the initial
attempt, **not a clean SIPp pass**. The revised scenario was subsequently tested
as follows. Timeout events alone do not prove a voicemail recording was saved.

## Final successful load run

An intermediate run (`results-20261201T174511Z-10567`) handled re-INVITEs but
reached the 420-second wrapper limit with two SIPp calls still active. The idle
timer had been attached only to the later mandatory receive. Adding the same
timer to the first optional receive was verified with a 15-second diagnostic,
then the full successful run below. Neither diagnostic is pooled into its counts.

Evidence directory on the VM: `results-20261201T175434Z-11536` (copied to host).
Command: `sudo bash run_loadtest.sh 10 5`. Start: 2026-12-01 17:54:35 UTC;
duration shown by SIPp: 298.66 seconds. The SIPp screen uses the guest's local
18:54:35 time; the result directory and queue event timestamps use UTC.

- SIPp exit code **0**, 10 successful scripted calls, 0 failed, 0 current calls.
- 10 initial INVITEs, 10 initial 200 responses and 10 ACKs.
- Eight in-dialog re-INVITEs answered with 200 and acknowledged by Asterisk.
- Ten remote BYEs answered with 200, no unexpected messages or retransmissions.
- 10 ENTERQUEUE, 4 CONNECT, 6 EXITWITHTIMEOUT, 0 ABANDON, 4 COMPLETEAGENT.
- Connected waits: 109, 6, 47, 90 seconds; mean **63 seconds**.
- Timeout waits: 121, 124, 120, 120, 122, 120 seconds.
- Mean wait until connection or exit across ten entries: **97.9 seconds**.
- Maximum distinct waiting callers: **5**, reconstructed from queue event IDs.
- Each agent connection recorded 31 seconds of talk time. These are controlled
  lab call durations, not a measure of voice quality.

These successful SIP exchanges do not prove a working voicemail fallback: this
run preceded the voicemail module fix. CDR rows for queue timeout exits ended at
the no-agent announcement. The mailbox was validated separately after repair.

## Media echo probe

Evidence directory: `media-20261201T174443Z-10396`. SIPp and capture exit code 0.
Ten-second call, captured on **lo** because both processes run in the same VM.
SIPp echoes Asterisk's IVR audio; this is not a two-person conversation.

| Direction | UDP ports | Codec | Packets | Observed loss | Mean delta | Mean jitter | Max jitter |
|---|---|---|---:|---|---:|---:|---:|
| Asterisk to SIPp | 12618 → 6200 | PCMU | 417 | 0 (0%) | 20.194 ms | 1.516 ms | 10.423 ms |
| SIPp echo to Asterisk | 6200 → 12618 | PCMU | 417 | 0 (0%) | 20.192 ms | 1.691 ms | 10.593 ms |

Both directions have SSRC 0x109068E8 because the echo returns the original RTP
packets. Stream times cover about 8.48 seconds of captured audio within the
ten-second SIP dialog. This verifies local packet exchange, not independent
speech streams, WAN performance, listening quality or a MOS score. The earlier
host-only capture contained only nine RTP packets across four short streams;
it is insufficient for a meaningful quality claim and is not used for this table.

## Separate voicemail fallback validation

Evidence directory: `voicemail-20261201T180224Z-12822`. The local-storage voicemail
application was restored after disabling autoload of the conflicting IMAP/ODBC
variants and restarting Asterisk while no calls were active. The registered
application name is **VoiceMail**, as printed by `core show applications`.

With both Sales members temporarily paused, one synthetic-tone caller entered
the queue at 1796148159 and exited with timeout at 1796148279: **120 seconds**.
The CDR records `VoiceMail`, `1000@voip`, ANSWERED, duration and billsec 180.
A new `msg0000` recording was saved in mailbox 1000@voip, metadata duration
**33 seconds**, message ID `1796148290-00000000`. The mailbox listing changed
from zero to one new message. A generated 440 Hz tone was sent as caller media;
it is not a fabricated human conversation. The WAV and metadata are retained
on the host; public metadata and the CDR are in `evidence/`.

Both queue members were unpaused after the test. This is a separate functional
test, not an additional row in either the nine-call manual window or ten-call
load window. Dynamic agent login/logout was subsequently validated separately.

## Dynamic agent login/logout validation

Evidence directory: `dynamic-20261201T182915Z-14098`, copied to the host. Four
authenticated calls as endpoint 2001, not the IP-identified `sipp-test` endpoint:
the SIPp socket bound to 127.0.0.1:5064. Each scenario requires a 401 challenge,
ACKs it, sends a second INVITE containing digest Authorization, ACKs the 200
answer and replies to the remote BYE. All four scenarios exited with code 0.

Before testing, the PJSIP dialplan accessor was corrected from `CHANNEL(peername)`
to `CHANNEL(endpoint)`. Sales static entries were disabled temporarily; Support
was not changed. The observed sequence was:

| Dialled code | Result variable | Recorded status | Sales members after the call |
|---|---|---|---|
| *88 | AQMSTATUS | ADDED | PJSIP/2001, dynamic |
| *88 again | AQMSTATUS | MEMBERALREADY | PJSIP/2001, dynamic, no duplicate |
| *89 | RQMSTATUS | REMOVED | None |
| *89 again | RQMSTATUS | NOTINQUEUE | None |

The queue log records `1796149756|1796149755.2|sales|PJSIP/2001|ADDMEMBER|`
and `1796149761|1796149760.6|sales|PJSIP/2001|REMOVEMEMBER|`.
Four CDR rows record source 2001, destinations *88/*89, context agent-control
and ANSWERED. The public `evidence/dynamic-*` files retain per-call SIPp output,
the membership snapshots, status logs, CDR, queue events and JSON summary.

The helper restored the original queues.conf and the two static Sales members
after testing. The endpoint-accessor correction remains installed. This proves
the SIP/dialplan membership path; it is not a claim that the Linphone buttons
were manually used or that a call was routed to the member during this test.
These four calls are excluded from the manual and load result columns.
