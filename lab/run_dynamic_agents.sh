#!/usr/bin/env bash
# sudo bash run_dynamic_agents.sh — real authenticated *88/*89 calls as agent 2001.
# No other calls or configuration edits should run during this short test.
set -euo pipefail
umask 022
(( EUID == 0 )) || { echo 'Run with sudo.' >&2; exit 2; }
cd "$(dirname "$0")"
AGENT_PASSWORD=${AGENT_PASSWORD:-Secret2001!}
test -r agent_control.xml
grep -Fq 'CHANNEL(endpoint)' /etc/asterisk/extensions.conf || {
    echo 'Install the corrected PJSIP agent-control dialplan first.' >&2; exit 2;
}
if asterisk -rx 'core show channels concise' | grep -q '^PJSIP/'; then
    echo 'Active calls exist; refusing to alter queue membership.' >&2; exit 2
fi
OUT="dynamic-$(date -u +%Y%m%dT%H%M%SZ)-$$"
mkdir "$OUT"
asterisk -rx 'queue show sales' > "$OUT/0-static-baseline.txt"
if grep -q '(dynamic)' "$OUT/0-static-baseline.txt"; then
    echo 'Existing dynamic members found; refusing to change their state.' >&2; exit 2
fi
cp -p /etc/asterisk/queues.conf "$OUT/queues-original.conf"
QSTART=$(wc -l < /var/log/asterisk/queue_log)
MSTART=$(wc -l < /var/log/asterisk/messages.log)
CSTART=$(wc -l < /var/log/asterisk/cdr-csv/Master.csv)
restore() {
    asterisk -rx 'queue remove member PJSIP/2001 from sales' >/dev/null
    cp -p "$OUT/queues-original.conf" /etc/asterisk/queues.conf
    asterisk -rx 'queue reload all' >/dev/null
    asterisk -rx 'queue show sales' > "$OUT/6-restored-static.txt"
}
trap restore EXIT
python3 - <<'PY'
from pathlib import Path
import re
p=Path('/etc/asterisk/queues.conf')
lines=p.read_text().splitlines(keepends=True)
sales=False
out=[]
for line in lines:
    m=re.match(r'\s*\[([^]]+)\]', line)
    if m: sales=m.group(1)=='sales'
    if sales and re.match(r'\s*member\s*=>', line):
        line='; disabled only for dynamic-agent test: '+line
    out.append(line)
p.write_text(''.join(out))
PY
asterisk -rx 'queue reload all' > "$OUT/reload.txt"
asterisk -rx 'queue show sales' > "$OUT/1-empty.txt"
if grep -q 'PJSIP/' "$OUT/1-empty.txt"; then
    echo 'Sales still has members after static removal; aborting.' >&2; exit 1
fi
call_agent() {
    local code=$1 name=$2
    set +e
    timeout --kill-after=5 30 sipp 192.168.56.100 -sf agent_control.xml -s "$code" \
        -i 127.0.0.1 -p 5064 -bind_local -mi 127.0.0.1 \
        -au 2001 -ap "$AGENT_PASSWORD" -m 1 -l 1 -nostdin \
        -trace_err -error_file "$OUT/$name-errors.txt" \
        > "$OUT/$name-sipp.txt" 2>&1
    local rc=$?
    set -e
    echo "$name exit_code=$rc" | tee -a "$OUT/run.txt"
    if (( rc != 0 )); then cat "$OUT/$name-sipp.txt"; return "$rc"; fi
    asterisk -rx 'queue show sales' > "$OUT/$name-queue.txt"
}
call_agent '*88' '2-login'
call_agent '*88' '3-repeat-login'
call_agent '*89' '4-logout'
call_agent '*89' '5-repeat-logout'
tail -n "+$((QSTART+1))" /var/log/asterisk/queue_log > "$OUT/queue-events.txt"
tail -n "+$((CSTART+1))" /var/log/asterisk/cdr-csv/Master.csv > "$OUT/cdr.csv"
tail -n "+$((MSTART+1))" /var/log/asterisk/messages.log \
    | grep -aE 'Agent (login|logout) PJSIP/2001:' > "$OUT/agent-status.txt"
python3 - "$OUT" <<'PY'
from pathlib import Path
import json, sys
p=Path(sys.argv[1])
for name in ('2-login','3-repeat-login'):
    s=(p/(name+'-queue.txt')).read_text()
    assert s.count('PJSIP/2001')==1 and '(dynamic)' in s, (name,s)
    assert 'PJSIP/2002' not in s
for name in ('4-logout','5-repeat-logout'):
    assert 'PJSIP/' not in (p/(name+'-queue.txt')).read_text(), name
s=(p/'agent-status.txt').read_text()
for expected in ('ADDED','MEMBERALREADY','REMOVED','NOTINQUEUE'):
    assert ': '+expected in s, (expected,s)
result={'authenticated_calls':4,'sipp_successes':4,'sipp_failures':0,
        'login_status':'ADDED','repeat_login_status':'MEMBERALREADY',
        'logout_status':'REMOVED','repeat_logout_status':'NOTINQUEUE',
        'dynamic_member':'PJSIP/2001','duplicate_members_created':0}
(p/'summary.json').write_text(json.dumps(result,indent=2)+'\n')
print(json.dumps(result,indent=2))
PY
restore
trap - EXIT
cat "$OUT/agent-status.txt" "$OUT/6-restored-static.txt"
echo "Evidence directory: $PWD/$OUT"
