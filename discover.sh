#!/bin/bash
# discover.sh - Step 1: ping sweep
# Pings every address in the subnet and saves the ones that reply.
#
# Usage:  ./discover.sh <subnet> <output.csv>
# Output: ip,mac

subnet=$1
out=$2

if [ -z "$subnet" ] || [ -z "$out" ]; then
    echo "Usage: $0 <subnet> <output.csv>"
    exit 1
fi

echo "ip,mac" > "$out"

# nmap -sn = ping sweep only (no port scan), -n = don't look up hostnames.
# Its output looks like this:
#   Nmap scan report for 192.168.1.1
#   Host is up (0.0021s latency).
#   MAC Address: B8:27:EB:12:34:56 (Raspberry Pi Foundation)
#
# awk: on a "Nmap scan report" line remember the IP (5th word),
#      on a "MAC Address" line remember the MAC (3rd word),
#      and print the previous host each time a new one starts.
nmap -sn -n "$subnet" | awk '
/Nmap scan report for/ { if (ip != "") print ip "," mac
                         ip = $5
                         mac = "" }
/MAC Address:/         { mac = $3 }
END                    { if (ip != "") print ip "," mac }
' >> "$out"

count=$(( $(wc -l < "$out") - 1 ))
echo "[discover] $count live host(s) found"
