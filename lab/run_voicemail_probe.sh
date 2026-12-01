#!/usr/bin/env bash
# sudo bash run_voicemail_probe.sh — single synthetic-tone voicemail fallback test.
set -euo pipefail
umask 022
(( EUID == 0 )) || { echo 'Run with sudo.' >&2; exit 2; }
cd "$(dirname "$0")"
asterisk -rx 'core show application VoiceMail'
asterisk -rx 'voicemail show users for voip'
python3 - <<'PY'
from pathlib import Path
s=Path('media_probe.xml').read_text()
s=s.replace('ivr-media-echo-probe', 'voicemail-generated-tone-probe')
s=s.replace('Ten seconds of IVR audio, echoed by SIPp -rtp_echo. Not an agent conversation.',
            'Synthetic generated-tone voicemail fallback test. Not human speech.')
s=s.replace('<pause milliseconds="10000"/>', '<nop><action><exec rtp_stream="/tmp/voip-test.ulaw,-1,0"/></action></nop>\n  <pause milliseconds="180000"/>')
Path('voicemail_probe.xml').write_text(s)
PY
sox -n -r 8000 -c 1 -e mu-law -t raw /tmp/voip-test.ulaw synth 1 sine 440 vol 0.05
OUT="voicemail-$(date -u +%Y%m%dT%H%M%SZ)-$$"
mkdir "$OUT"
asterisk -rx 'queue show sales' > "$OUT/queue-before.txt"
if grep -q '(paused' "$OUT/queue-before.txt"; then
    echo 'Queue already has paused members; refusing to alter existing pause state.' >&2
    exit 2
fi
QSTART=$(wc -l < /var/log/asterisk/queue_log)
CSTART=$(wc -l < /var/log/asterisk/cdr-csv/Master.csv)
find /var/spool/asterisk/voicemail/voip/1000 -type f -name 'msg*.txt' 2>/dev/null | sort > "$OUT/messages-before.txt" || true
cleanup() {
    asterisk -rx 'queue unpause member PJSIP/2001 queue sales' > /dev/null
    asterisk -rx 'queue unpause member PJSIP/2002 queue sales' > /dev/null
}
trap cleanup EXIT
asterisk -rx 'queue pause member PJSIP/2001 queue sales reason voicemail-probe'
asterisk -rx 'queue pause member PJSIP/2002 queue sales reason voicemail-probe'
set +e
timeout 200 sipp 192.168.56.100 -sf voicemail_probe.xml -m 1 -l 1 \
    -i 192.168.56.100 -p 5063 -mi 192.168.56.100 -min_rtp_port 6200 -max_rtp_port 6202 \
    -nostdin -trace_msg -message_file "$OUT/sip-messages.txt" > "$OUT/sipp-output.txt" 2>&1
RC=$?
set -e
echo "sipp_exit_code=$RC" > "$OUT/run.txt"
tail -n "+$((QSTART+1))" /var/log/asterisk/queue_log > "$OUT/queue-events.txt"
tail -n "+$((CSTART+1))" /var/log/asterisk/cdr-csv/Master.csv > "$OUT/cdr.csv"
find /var/spool/asterisk/voicemail/voip/1000 -type f -name 'msg*.txt' | sort > "$OUT/messages-after.txt"
comm -13 "$OUT/messages-before.txt" "$OUT/messages-after.txt" > "$OUT/new-messages.txt"
while IFS= read -r message; do
    cp "$message" "$OUT/"
    base=${message%.txt}
    test ! -f "$base.wav" || cp "$base.wav" "$OUT/"
done < "$OUT/new-messages.txt"
cleanup
trap - EXIT
asterisk -rx 'voicemail show users for voip' > "$OUT/mailboxes.txt"
cat "$OUT/run.txt" "$OUT/queue-events.txt" "$OUT/new-messages.txt" "$OUT/mailboxes.txt"
tail -35 "$OUT/sipp-output.txt"
echo "Evidence directory: $PWD/$OUT"
exit "$RC"
