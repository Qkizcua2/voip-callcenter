# Presentation notes — maximum ten minutes

Preparation material, not a record of a presentation already delivered. Both
presenters must read, adapt and rehearse it. No GitHub demonstration is required:
use the website, slides and the real laboratory evidence.

## Proposed timing and roles

| Time | Presenter | Slides | Purpose |
|---|---|---|---|
| 0:00–0:40 | Sergio | 1–2 | Topic and the three call-center functions |
| 0:40–1:20 | Sergio | 3 | Actual call flow |
| 1:20–2:00 | Sergio | 4 | Platform context |
| 2:00–3:30 | Sergio | 5–7 | Asterisk, endpoints, IVR and queue configuration |
| 3:30–5:00 | Sergio | 8 | Short live Sales call; show retained evidence if unavailable |
| 5:00–6:40 | Carlos | 9 | Interpret the real results |
| 6:40–8:10 | Carlos | 10 | Platform comparison, assessment and contribution |
| 8:10–9:30 | Carlos | 11 | Limits, future work and conclusion |
| 9:30–10:00 | Both | 12 | Finish, allowing a small timing buffer |

Do not rerun the five-minute load test or the three-minute voicemail test during
the ten-minute presentation. Show their retained output instead. Rehearse aloud:
the timing table is a target, not a guarantee of actual speaking time.

## Suggested English script — Sergio

### Slides 1–2

“Our topic is a call center on Asterisk. We focus on three functions: an IVR
lets the caller select a service, a queue manages callers waiting for service,
and an agent handles the conversation. The objective is to connect these
functions in a working laboratory and verify them using real evidence.”

### Slide 3

“Caller 1000 dials 500. The IVR offers Sales and Support. Digit one selects
Sales, which rings its configured agents. Digit two selects Support. If the
caller sends no digit, the IVR defaults to Sales. A queue timeout follows the
no-agent announcement and voicemail path. The IVR timeout and queue timeout
are different events.”

### Slide 4

“These platforms operate at different levels. Asterisk is a telephony engine;
FreePBX provides web-based administration of an Asterisk PBX. VICIdial is a
contact center suite, while cloud services operate more of the infrastructure
for the customer. Our choice exposes the configuration for learning; it is not
a claim that self-managed Asterisk is always the cheapest solution.”

### Slides 5–7

“The VM runs Asterisk 20, and Linphone on the Windows host provides the caller
and agent accounts. The host-only network connects them at 192.168.56.100.
PJSIP defines endpoints, authentication and contacts. The dialplan stores the
selected queue in a channel variable, so both menu options use the same queue
context. Sales uses ringall; Support has one member, so we do not claim a
performance comparison between queue strategies.”

### Slide 8 — short demonstration

“We will now show the Sales path: caller 1000 calls 500, sends digit one, and
agent 2001 answers. The softphone shows the call, while the server's CONNECT
event is the evidence of agent service. If the live environment is unavailable,
the website retains the actual screenshots, CDR excerpt and queue results.”

Use the call controls, not the slide script, to place the call. Hang up after a
short connection. Do not promise that registration or audio will work without a
pre-presentation check. Transfer to Carlos at approximately five minutes.

## Suggested English script — Carlos

### Slide 9 — measured outcomes

“The measurements separate the manual calls from the final automated load run.
The manual window contains nine queue entries, three agent connections, five
queue timeout exits and one caller abandonment. For the connected callers, the
mean wait was six seconds.

In the final load run, all ten SIPp scenarios completed without failure. The
queue log records four agent connections and six timeout exits. At most five
callers were waiting, and the mean wait for the connected callers was 63
seconds. Ten successful SIP scenarios do not mean ten agent-served calls:
Asterisk answers the SIP dialog to play the IVR before an agent connects.

CDR rows must also be interpreted carefully. Retries create extra records, so
the number of CSV rows is not the number of callers. We count unique queue
entries and use CONNECT events for agent service.

Two separate tests complement those results. A local IVR echo probe captured
417 RTP packets in each direction without observed loss. This was an echo
inside one VM, not a WAN benchmark or two-person conversation. After repairing
the voicemail modules, a synthetic-tone caller waited 120 seconds and saved a
33-second message. Neither separate probe is included in the load table.”

### Slide 10 — assessment and contribution

“The main advantage of Asterisk is control over call handling. The trade-off is
the expertise needed to configure, secure and operate it. Free licensing does
not remove administration costs. A managed service may be a better fit for an
organization without its own telephony support.

The contribution is the connection between configuration and evidence, rather
than a new queue algorithm. The deliverables combine a unified IVR-to-queue
design, generated prompts, configuration examples and repeatable tests. Dynamic
login and logout were validated using four authenticated calls as agent 2001:
login added the member; repeated login did not duplicate it; logout removed it;
and repeated logout correctly reported that it was absent. The static queue was
restored afterwards.”

### Slide 11 — conclusion

“This deployment has one server, few endpoints and a voice-only workflow. It
does not demonstrate high availability, omnichannel handling or maximum
production capacity. Future work could include secure signalling and media,
better agent integration, monitoring and recovery from server failure.

The main lesson is to verify each layer separately. A SIP answer is not an
agent answer, a queue timeout is not proof of a voicemail recording, and a
loaded module does not necessarily mean its application is registered. Our
retained evidence makes those distinctions visible. Thank you.”

## Likely questions

- **Why Asterisk?** Programmable call handling and visibility of the course's mechanisms.
- **What do SIP and RTP do?** SIP controls the session; RTP carries media.
- **What is 63 seconds?** Mean queue wait for the four connected callers in the final load run.
- **Did all ten callers reach an agent?** No: four connected, six left on queue timeout.
- **Was audio quality measured over the Internet?** No: a short synthetic local echo probe was measured.
- **Why no agent connection on Support?** Routing/ringing were recorded; no connected Support test was retained.
- **Who did which task?** Describe only work each person actually performed. A shared document or an
  AI-assisted script is not evidence that both authors independently configured the VM.

## Before presenting

Check the teacher's actual deadline and submission channel; this guide does not
establish them. Submit the website URL through that channel. Check both accounts
and queue membership before the demo. Keep the published screenshots available
as a fallback and clearly identify them as retained evidence, not a live call.
