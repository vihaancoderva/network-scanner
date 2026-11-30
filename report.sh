#!/usr/bin/env bash
# report.sh - Step 4: combine everything into one CSV + a readable summary.
#
# Usage:  ./report.sh <vendors.csv> <ports.csv> <outdir>
# Writes: <outdir>/network_report.csv   ip,mac,vendor,port,protocol,service,version,category
#         <outdir>/summary.txt

vendors="$1"
ports="$2"
outdir="$3"

if [[ ! -f "$vendors" || ! -f "$ports" || -z "$outdir" ]]; then
    echo "Usage: $0 <vendors.csv> <ports.csv> <outdir>" >&2
    exit 1
fi

report="$outdir/network_report.csv"
summary="$outdir/summary.txt"

# Join the two files on the ip column (like a SQL join, done in awk).
# 1st file (ports):   remember every open port line for each ip.
# 2nd file (vendors): for each host print one row per open port,
#                     or a single row with empty port columns if it has none.
awk -F, '
function category(port, service) {
    if (service ~ /ssh/   || port == 22)                       return "SSH"
    if (service ~ /https|ssl\/http/ || port == 443 || port == 8443) return "HTTPS"
    if (service ~ /http/  || port == 80 || port == 8080)       return "HTTP"
    return "Other"
}
NR == FNR {
    if (FNR == 1) next
    n[$1]++
    row[$1, n[$1]] = $2 "," $3 "," $4 "," $5 "," category($2, $4)
    next
}
FNR == 1 { print "ip,mac,vendor,port,protocol,service,version,category"; next }
{
    if (n[$1] == 0) print $0 ",,,,,"
    else for (i = 1; i <= n[$1]; i++) print $0 "," row[$1, i]
}' "$ports" "$vendors" > "$report"

# Human-readable summary
{
    echo "=============================================="
    echo " Network Scan Summary - $(date '+%Y-%m-%d %H:%M')"
    echo "=============================================="
    echo "Live hosts      : $(( $(wc -l < "$vendors") - 1 ))"
    echo "Open ports      : $(( $(wc -l < "$ports") - 1 ))"
    echo "Hosts with SSH  : $(awk -F, '$8 == "SSH"   { print $1 }' "$report" | sort -u | wc -l)"
    echo "Hosts with web  : $(awk -F, '$8 == "HTTP" || $8 == "HTTPS" { print $1 }' "$report" | sort -u | wc -l)"
    echo
    echo "--- Hosts ---"
    awk -F, 'NR > 1 { printf "  %-16s %-18s %s\n", $1, ($2 == "" ? "-" : $2), $3 }' "$vendors"
    echo
    echo "--- Open services ---"
    awk -F, 'NR > 1 && $4 != "" { printf "  %-16s %5s/%-4s %-10s %-6s %s\n", $1, $4, $5, $6, $8, $7 }' "$report"
    echo
    echo "--- Devices per vendor ---"
    tail -n +2 "$vendors" | cut -d, -f3 | sort | uniq -c | sort -rn | sed 's/^/  /'
} > "$summary"

echo "[report] wrote $report and $summary"
