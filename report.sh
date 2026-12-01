#!/bin/bash
# report.sh - Step 5: final CSV report + summary
# Combines vendors.csv and ports.csv into one file, one row per open port.
#
# Usage:  ./report.sh <vendors.csv> <ports.csv> <outdir>

vendors=$1
ports=$2
outdir=$3

if [ ! -f "$vendors" ] || [ ! -f "$ports" ] || [ -z "$outdir" ]; then
    echo "Usage: $0 <vendors.csv> <ports.csv> <outdir>"
    exit 1
fi

report="$outdir/network_report.csv"
summary="$outdir/summary.txt"

echo "ip,mac,vendor,port,protocol,service,version,category" > "$report"

# For each host...
tail -n +2 "$vendors" | while IFS=, read -r ip mac vendor; do

    # how many open ports does this host have?
    n=$(grep -c "^$ip," "$ports")

    if [ "$n" -eq 0 ]; then
        # no open ports: one row with the port columns empty
        echo "$ip,$mac,$vendor,,,,," >> "$report"
    else
        # one row per open port
        grep "^$ip," "$ports" | while IFS=, read -r pip port proto service version; do
            case "$service" in
                *ssh*)         category="SSH" ;;
                *https*|*ssl*) category="HTTPS" ;;
                *http*)        category="HTTP" ;;
                *)             category="Other" ;;
            esac
            echo "$ip,$mac,$vendor,$port,$proto,$service,$version,$category" >> "$report"
        done
    fi
done

# Counts for the summary
hosts=$(( $(wc -l < "$vendors") - 1 ))
open=$(( $(wc -l < "$ports") - 1 ))
ssh=$(grep -c ",SSH$" "$report")
web=$(grep -c -E ",HTTPS?$" "$report")

# Write the summary file
{
    echo "=========================================="
    echo " Network Scan Summary - $(date '+%Y-%m-%d %H:%M')"
    echo "=========================================="
    echo "Live hosts     : $hosts"
    echo "Open ports     : $open"
    echo "SSH services   : $ssh"
    echo "Web services   : $web"
    echo
    echo "--- Hosts ---"
    awk -F, 'NR > 1 { printf "  %-16s %-18s %s\n", $1, $2, $3 }' "$vendors"
    echo
    echo "--- Open services ---"
    awk -F, 'NR > 1 && $4 != "" { printf "  %-16s %-6s %-10s %-6s %s\n", $1, $4, $6, $8, $7 }' "$report"
    echo
    echo "--- Devices per vendor ---"
    tail -n +2 "$vendors" | cut -d, -f3 | sort | uniq -c | sort -rn
} > "$summary"

echo "[report] saved $report and $summary"
