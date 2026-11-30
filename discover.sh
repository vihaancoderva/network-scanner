#!/usr/bin/env bash
# discover.sh - Step 1: ping sweep.
# Finds which hosts on a subnet are online and records their MAC addresses.
#
# Usage:  ./discover.sh <subnet> <output.csv>
#   e.g.  ./discover.sh 192.168.1.0/24 results/hosts.csv
# Output: CSV with columns  ip,mac

subnet="$1"
out="$2"

if [[ -z "$subnet" || -z "$out" ]]; then
    echo "Usage: $0 <subnet> <output.csv>" >&2
    exit 1
fi

echo "ip,mac" > "$out"

if [[ $EUID -eq 0 ]] && command -v arp-scan >/dev/null 2>&1; then
    # Method A (needs root): arp-scan sends an ARP request to every address.
    # Every device on the LAN has to answer ARP, even ones that block ping,
    # and the reply contains the MAC address directly.
    # --plain output is:  <ip> <tab> <mac> <tab> <vendor>
    arp-scan --quiet --plain "$subnet" 2>/dev/null |
        awk '{ print $1 "," toupper($2) }' |
        sort -t, -k1,1V -u >> "$out"
else
    # Method B: nmap ping sweep (-sn = "is it up?", no port scan; -n = no DNS).
    # Normal nmap output looks like:
    #   Nmap scan report for 192.168.1.1
    #   Host is up (0.0021s latency).
    #   MAC Address: AA:BB:CC:DD:EE:FF (Vendor)      <- only when run as root
    nmap -sn -n "$subnet" 2>/dev/null |
        awk '/^Nmap scan report for/ { if (ip != "") print ip "," mac
                                        ip = $NF; gsub(/[()]/, "", ip); mac = "" }
             /^MAC Address:/        { mac = $3 }
             END                    { if (ip != "") print ip "," mac }' > "$out.tmp"

    # Without root nmap cannot see MACs, but the ping sweep has just filled
    # the kernel's ARP cache, so fill any gaps from "ip neigh".
    while IFS=, read -r ip mac; do
        if [[ -z "$mac" ]] && command -v ip >/dev/null 2>&1; then
            mac=$(ip neigh show "$ip" | awk '{ for (i = 1; i < NF; i++) if ($i == "lladdr") print toupper($(i+1)) }')
        fi
        echo "$ip,$mac"
    done < "$out.tmp" >> "$out"
    rm -f "$out.tmp"
fi

count=$(( $(wc -l < "$out") - 1 ))
echo "[discover] $count live host(s) found on $subnet"
