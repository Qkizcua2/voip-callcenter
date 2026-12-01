#!/usr/bin/env bash
# sudo bash run_media_probe.sh — run separately from load tests.
set -euo pipefail
umask 022
cd "$(dirname "$0")"
(( EUID == 0 )) || { echo 'Run with sudo.' >&2; exit 2; }
OUT="media-$(date -u +%Y%m%dT%H%M%SZ)-$$"
mkdir "$OUT"
CAPFILE=$(mktemp /tmp/voip-echo-XXXXXX.pcapng)
chmod 666 "$CAPFILE"
# Both programs run inside the same VM, so traffic to its own address uses lo.
tshark -i lo -a duration:15 \
    -f 'port 5060 or (udp portrange 10000-20000)' \
    -w "$CAPFILE" > "$OUT/capture.txt" 2>&1 &
CAP=$!
trap 'kill -INT "$CAP" 2>/dev/null || true' EXIT
sleep 2
set +e
timeout 20 sipp 192.168.56.100 -sf media_probe.xml -m 1 -l 1 \
    -i 192.168.56.100 -p 5063 -mi 192.168.56.100 \
    -min_rtp_port 6200 -max_rtp_port 6202 \
    -nostdin -rtp_echo -trace_msg -message_file "$OUT/sip-messages.txt" \
    > "$OUT/sipp-output.txt" 2>&1
RC=$?
wait "$CAP"
CAPRC=$?
set -e
trap - EXIT
cp "$CAPFILE" "$OUT/ivr-echo.pcapng"
chmod 644 "$CAPFILE"
echo "capture_exit_code=$CAPRC" > "$OUT/run.txt"
echo "sipp_exit_code=$RC" >> "$OUT/run.txt"
tshark -r "$OUT/ivr-echo.pcapng" -q -z rtp,streams > "$OUT/rtp-streams.txt" 2>&1
tshark -r "$OUT/ivr-echo.pcapng" -Y sip -T fields \
    -e frame.number -e frame.time_relative -e ip.src -e ip.dst \
    -e sip.Method -e sip.Status-Code -e sip.Call-ID > "$OUT/sip-sequence.tsv" 2>/dev/null
cat "$OUT/run.txt" "$OUT/rtp-streams.txt"
tail -35 "$OUT/sipp-output.txt"
echo "Evidence directory: $PWD/$OUT"
exit "$RC"
