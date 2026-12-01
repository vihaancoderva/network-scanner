#!/bin/bash
# macvendor.sh - Step 2: MAC address vendor lookup
# The first 6 hex digits of a MAC address tell you who made the device.
# nmap comes with a list of these prefixes, so we just grep it.
#
# Usage:  ./macvendor.sh <hosts.csv> <output.csv>
# Input:  ip,mac
# Output: ip,mac,vendor

in=$1
out=$2
db=/usr/share/nmap/nmap-mac-prefixes   # lines look like: B827EB Raspberry Pi Foundation

if [ ! -f "$in" ]; then
    echo "Usage: $0 <hosts.csv> <output.csv>"
    exit 1
fi

if [ ! -f "$db" ]; then
    echo "[macvendor] warning: $db not found, vendors will be Unknown"
fi

echo "ip,mac,vendor" > "$out"

# Read hosts.csv line by line (tail skips the header line)
tail -n +2 "$in" | while IFS=, read -r ip mac; do

    if [ -z "$mac" ]; then
        vendor="Unknown (no MAC)"      # usually this machine itself
    else
        # B8:27:EB:12:34:56  ->  B827EB
        prefix=$(echo "$mac" | tr -d ':' | cut -c1-6 | tr 'a-f' 'A-F')

        # find the line starting with that prefix, keep everything after the first space
        vendor=$(grep "^$prefix " "$db" 2>/dev/null | cut -d' ' -f2- | tr -d ',')

        if [ -z "$vendor" ]; then
            vendor="Unknown"
        fi
    fi

    echo "$ip,$mac,$vendor" >> "$out"
done

echo "[macvendor] vendors looked up"
