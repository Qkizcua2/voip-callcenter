#!/usr/bin/env bash
# Interactive observer for the manual Linphone demonstration; it does not place calls.
# sudo bash run_demo.sh
set -euo pipefail
umask 022
(( EUID == 0 )) || { echo 'Run with sudo.' >&2; exit 2; }
OUT="demo-$(date -u +%Y%m%dT%H%M%SZ)-$$"
mkdir "$OUT"
QLOG=/var/log/asterisk/queue_log
CDR=/var/log/asterisk/cdr-csv/Master.csv
QSTART=$(wc -l < "$QLOG")
CSTART=$(wc -l < "$CDR")
asterisk -rx 'pjsip show contacts' | tee "$OUT/contacts.txt"
asterisk -rx 'queue show' | tee "$OUT/queues-before.txt"
read -r -p 'Caller 1000: dial 500, send 1; answer on agent 2001. Press Enter once bridged. '
asterisk -rx 'core show channels concise' | tee "$OUT/bridge-channels.txt"
asterisk -rx 'queue show sales' | tee "$OUT/queue-during.txt"
read -r -p 'Hang up in Linphone, then press Enter. '
tail -n "+$((QSTART+1))" "$QLOG" > "$OUT/queue-events.txt"
tail -n "+$((CSTART+1))" "$CDR" > "$OUT/cdr.csv"
cat "$OUT/queue-events.txt"
echo "Evidence directory: $PWD/$OUT"
echo 'Repeat with digit 2 to test Support; only agent 2002 is a member.'
