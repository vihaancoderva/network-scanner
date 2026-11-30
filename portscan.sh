#!/usr/bin/env bash
# portscan.sh - Step 3: port scanning + open service detection.
# Scans every live host for open TCP ports and asks nmap to identify
# the service behind each one (e.g. port 22 -> ssh / OpenSSH 8.9).
#
# Usage:  ./portscan.sh <hosts.csv> <output.csv> [ports] [fast]
#   ports : nmap port spec, e.g. "22,80,443" or "1-1024" (default: top 100 ports)
#   fast  : pass "fast" to skip version detection (much quicker)
# Output: ip,port,protocol,service,version

in="$1"
out="$2"
ports="${3:-}"
mode="${4:-}"

if [[ ! -f "$in" ]]; then
    echo "Usage: $0 <hosts.csv> <output.csv> [ports] [fast]   (input file not found)" >&2
    exit 1
fi

# Take the ip column (skip the header) into a plain list for nmap -iL
ipfile=$(mktemp)
tail -n +2 "$in" | cut -d, -f1 | grep -v '^$' > "$ipfile"

echo "ip,port,protocol,service,version" > "$out"

if [[ ! -s "$ipfile" ]]; then
    echo "[portscan] no hosts to scan"
    rm -f "$ipfile"
    exit 0
fi

opts=(-n -Pn -T4 --open -oG -)         # -oG - : "grepable" output to stdout, easy to parse
if [[ -n "$ports" ]]; then opts+=(-p "$ports"); else opts+=(--top-ports 100); fi
if [[ "$mode" != "fast" ]]; then opts+=(-sV --version-light); fi

# A grepable line looks like:
# Host: 192.168.1.10 ()  Ports: 22/open/tcp//ssh//OpenSSH 8.9p1/, 80/open/tcp//http//nginx 1.18.0/
# Each port entry has exactly 7 "/" separators:  port/state/proto//service//version/
# Version text can itself contain ", " so we can't just split on commas -
# instead we pull out one "port/.../.../" entry at a time with match().
# Then split on "/":  1=port 2=state 3=proto 4=  5=service 6=  7=version
nmap "${opts[@]}" -iL "$ipfile" 2>/dev/null |
awk '/Ports:/ {
    ip = $2
    match($0, /Ports: [^\t]*/)
    list = substr($0, RSTART + 7, RLENGTH - 7)
    while (match(list, /[0-9]+\/[^\/]*\/[^\/]*\/[^\/]*\/[^\/]*\/[^\/]*\/[^\/]*\//)) {
        entry = substr(list, RSTART, RLENGTH)
        list  = substr(list, RSTART + RLENGTH)
        split(entry, f, "/")
        if (f[2] != "open") continue
        service = (f[5] == "" ? "unknown" : f[5])
        version = f[7]; gsub(/, */, " ", version)
        print ip "," f[1] "," f[3] "," service "," version
    }
}' >> "$out"

rm -f "$ipfile"
echo "[portscan] $(( $(wc -l < "$out") - 1 )) open port(s) found"
