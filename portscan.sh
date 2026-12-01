#!/bin/bash
# portscan.sh - Step 3: port scanning + service detection
# For each live host, checks which ports are open and what service
# is running on them (e.g. port 22 = ssh, port 80 = http).
#
# Usage:  ./portscan.sh <hosts.csv> <output.csv> [ports]
# Output: ip,port,protocol,service,version

in=$1
out=$2
ports=${3:-21,22,23,25,53,80,443,3389,8080}

if [ ! -f "$in" ]; then
    echo "Usage: $0 <hosts.csv> <output.csv> [ports]"
    exit 1
fi

echo "ip,port,protocol,service,version" > "$out"

# Loop over every IP in hosts.csv (skip header, take column 1)
for ip in $(tail -n +2 "$in" | cut -d, -f1); do
    echo "  scanning $ip ..."

    # -sV    = detect service and version
    # -Pn    = we already know the host is up, don't ping again
    # --open = only show open ports
    #
    # nmap prints lines like:
    #   PORT   STATE SERVICE VERSION
    #   22/tcp open  ssh     OpenSSH 8.9p1 Ubuntu
    #   80/tcp open  http    nginx 1.18.0
    #
    # awk: if the 2nd word is "open", split "22/tcp" into 22 and tcp,
    #      3rd word is the service, everything after that is the version.
    nmap -sV -Pn -n --open -p "$ports" "$ip" | awk -v ip="$ip" '
    $2 == "open" {
        split($1, p, "/")
        version = ""
        for (i = 4; i <= NF; i++) version = version $i " "
        gsub(/,/, "", version)            # commas would break the CSV
        sub(/ $/, "", version)            # remove the last space
        print ip "," p[1] "," p[2] "," $3 "," version
    }' >> "$out"
done

count=$(( $(wc -l < "$out") - 1 ))
echo "[portscan] $count open port(s) found"
