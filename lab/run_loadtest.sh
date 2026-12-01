#!/usr/bin/env bash
# Run inside the lab VM: sudo bash run_loadtest.sh [calls] [parallel]
# Results are kept in a new directory on each invocation; no logs are truncated.
set -euo pipefail
umask 022
cd "$(dirname "$0")"
CALLS=${1:-10}
PARALLEL=${2:-5}
[[ "$CALLS" =~ ^[1-9][0-9]*$ && "$PARALLEL" =~ ^[1-9][0-9]*$ ]] || exit 2
if (( EUID != 0 )); then
    echo "Run with sudo so the Asterisk socket and logs can be read." >&2
    exit 2
fi
for cmd in sipp asterisk timeout python3; do command -v "$cmd" >/dev/null; done
test -r load_uac.xml
OUT="results-$(date -u +%Y%m%dT%H%M%SZ)-$$"
mkdir "$OUT"
QLOG=/var/log/asterisk/queue_log
CDR=/var/log/asterisk/cdr-csv/Master.csv
QSTART=$(wc -l < "$QLOG")
CSTART=$(wc -l < "$CDR")
printf 'calls=%s\nparallel=%s\nqueue_start_line=%s\ncdr_start_line=%s\n' \
    "$CALLS" "$PARALLEL" "$QSTART" "$CSTART" > "$OUT/run.txt"
echo "Evidence directory: $PWD/$OUT"
asterisk -rx 'queue show sales' > "$OUT/queue-before.txt"
set +e
timeout 420 sipp 192.168.56.100 -sf load_uac.xml -s 500 \
    -r 2 -rp 3000 -l "$PARALLEL" -m "$CALLS" -nostdin -aa \
    -trace_err -error_file "$OUT/sipp-errors.txt" \
    -trace_msg -message_file "$OUT/sipp-messages.txt" \
    > "$OUT/sipp-output.txt" 2>&1 &
SP=$!
while kill -0 "$SP" 2>/dev/null; do
    date -u +%FT%TZ >> "$OUT/channels.txt"
    asterisk -rx 'core show channels concise' >> "$OUT/channels.txt"
    sleep 3
done
wait "$SP"
RC=$?
set -e
echo "sipp_exit_code=$RC" >> "$OUT/run.txt"
tail -n "+$((QSTART+1))" "$QLOG" > "$OUT/queue-events.txt"
tail -n "+$((CSTART+1))" "$CDR" > "$OUT/cdr.csv"
asterisk -rx 'queue show sales' > "$OUT/queue-after.txt"
python3 - "$OUT" <<'PY'
import collections, json, pathlib, sys
p = pathlib.Path(sys.argv[1])
counts = collections.Counter()
waiting = set()
peak = 0
connected_waits, all_waits, calls = [], [], []
for line in (p / 'queue-events.txt').read_text().splitlines():
    f = line.split('|')
    if len(f) < 5:
        continue
    event = f[4]
    counts[event] += 1
    if event == 'ENTERQUEUE':
        waiting.add(f[1])
        peak = max(peak, len(waiting))
    elif event == 'CONNECT':
        waiting.discard(f[1])
        wait = int(f[5])
        connected_waits.append(wait)
        all_waits.append(wait)
        calls.append({'id': f[1], 'event': event, 'wait_seconds': wait})
    elif event in ('EXITWITHTIMEOUT', 'ABANDON'):
        waiting.discard(f[1])
        wait = int(f[7])
        all_waits.append(wait)
        calls.append({'id': f[1], 'event': event, 'wait_seconds': wait})
mean = lambda xs: sum(xs) / len(xs) if xs else None
summary = {'events': dict(counts), 'peak_waiting': peak,
           'connected_mean_wait_seconds': mean(connected_waits),
           'all_mean_wait_seconds': mean(all_waits), 'calls': calls}
(p / 'summary.json').write_text(json.dumps(summary, indent=2) + '\n')
print(json.dumps(summary, indent=2))
PY
cat "$OUT/run.txt"
tail -55 "$OUT/sipp-output.txt"
echo "Evidence directory: $PWD/$OUT"
exit "$RC"
