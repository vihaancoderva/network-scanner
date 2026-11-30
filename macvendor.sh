#!/usr/bin/env bash
# macvendor.sh - Step 2: MAC address vendor lookup.
# The first 3 bytes of a MAC (the "OUI") identify the manufacturer.
# We look that prefix up in the OUI database that ships with nmap/arp-scan,
# so no internet connection is needed.
#
# Usage:  ./macvendor.sh <hosts.csv> <output.csv>
# Input:  ip,mac
# Output: ip,mac,vendor

in="$1"
out="$2"

if [[ ! -f "$in" ]]; then
    echo "Usage: $0 <hosts.csv> <output.csv>   (input file not found)" >&2
    exit 1
fi

# Find a vendor database. Both files have the format:  <6 hex digits> <vendor name>
db=""
for f in /usr/share/nmap/nmap-mac-prefixes /usr/share/arp-scan/ieee-oui.txt "$(dirname "$0")/oui.txt"; do
    if [[ -f "$f" ]]; then db="$f"; break; fi
done
if [[ -z "$db" ]]; then
    echo "[macvendor] no OUI database found - vendors will show as Unknown" >&2
    db=/dev/null
fi

# awk reads two files:
#   1st (NR==FNR): the database  -> build table vendor["B827EB"] = "Raspberry Pi Foundation"
#   2nd          : our hosts.csv -> look each MAC up in that table
awk '
NR == FNR {
    if ($0 ~ /^#/) next                 # skip comment lines
    prefix = toupper($1)
    $1 = ""; sub(/^[ \t]+/, "")         # what is left of the line is the vendor name
    vendor[prefix] = $0
    next
}
FNR == 1 { print "ip,mac,vendor"; next }  # header of hosts.csv
{
    split($0, f, ",")
    ip = f[1]; mac = f[2]
    key = toupper(mac); gsub(/[:-]/, "", key); key = substr(key, 1, 6)

    if (mac == "")
        v = "Unknown (no MAC)"
    else if (key in vendor)
        v = vendor[key]
    else if (substr(key, 2, 1) ~ /[26AE]/)
        v = "Randomized (private MAC)"   # phones/laptops hiding their real MAC
    else
        v = "Unknown"

    gsub(/, */, " ", v)                   # a comma would break the CSV
    print ip "," mac "," v
}' "$db" "$in" > "$out"

echo "[macvendor] vendors looked up for $(( $(wc -l < "$out") - 1 )) host(s)"
