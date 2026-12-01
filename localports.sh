#!/bin/bash
# localports.sh - Step 4: ports open on THIS machine (netstat)
#
# Usage:  ./localports.sh <output.csv>
# Output: protocol,address,port,program

out=$1

if [ -z "$out" ]; then
    echo "Usage: $0 <output.csv>"
    exit 1
fi

echo "protocol,address,port,program" > "$out"

# netstat -tulnp = tcp + udp, listening only, numbers not names, show program
# Output lines look like:
#   tcp   0   0 0.0.0.0:22   0.0.0.0:*   LISTEN   801/sshd
# 4th word is address:port, last word is the program.
# The first 2 lines are headers, so start at line 3.
netstat -tulnp | awk 'NR > 2 {
    port = $4; sub(/.*:/, "", port)        # keep what is after the last ":"
    addr = $4; sub(/:[^:]*$/, "", addr)    # keep what is before the last ":"
    print $1 "," addr "," port "," $NF
}' >> "$out"

count=$(( $(wc -l < "$out") - 1 ))
echo "[localports] $count listening port(s) on this machine"
