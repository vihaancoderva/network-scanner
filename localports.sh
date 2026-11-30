#!/usr/bin/env bash
# localports.sh - Extra: services listening on THIS machine (netstat / ss).
# Port scanning shows other devices from the outside; this shows your own
# machine from the inside.
#
# Usage:  ./localports.sh <output.csv>
# Output: protocol,local_address,port,process

out="$1"
if [[ -z "$out" ]]; then
    echo "Usage: $0 <output.csv>" >&2
    exit 1
fi

echo "protocol,local_address,port,process" > "$out"

if command -v netstat >/dev/null 2>&1; then
    # netstat -tulnp columns: Proto Recv-Q Send-Q Local-Address Foreign-Address State PID/Program
    # (UDP lines have no State column, so the program is always the last field)
    netstat -tulnp 2>/dev/null |
        awk '$1 ~ /^(tcp|udp)/ {
                 addr = $4; port = addr; sub(/.*:/, "", port); sub(/:[^:]*$/, "", addr)
                 proc = ($NF ~ /\// ? $NF : "-")
                 print $1 "," addr "," port "," proc }' >> "$out"
elif command -v ss >/dev/null 2>&1; then
    # ss -tulnp columns: Netid State Recv-Q Send-Q Local-Address:Port Peer-Address:Port Process
    ss -tulnp 2>/dev/null |
        awk 'NR > 1 {
                 addr = $5; port = addr; sub(/.*:/, "", port); sub(/:[^:]*$/, "", addr)
                 proc = $7; if (proc == "") proc = "-"
                 match(proc, /"[^"]*"/); if (RSTART) proc = substr(proc, RSTART + 1, RLENGTH - 2)
                 print $1 "," addr "," port "," proc }' >> "$out"
else
    echo "[localports] neither netstat nor ss is installed" >&2
fi

echo "[localports] $(( $(wc -l < "$out") - 1 )) listening socket(s) on this machine"
