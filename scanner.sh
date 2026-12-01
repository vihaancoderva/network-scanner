#!/bin/bash
# scanner.sh - Network Scanner & Analyzer (main script)
#
# Usage:   sudo ./scanner.sh [subnet] [ports]
# Example: sudo ./scanner.sh
#          sudo ./scanner.sh 192.168.1.0/24
#          sudo ./scanner.sh 192.168.1.0/24 22,80,443
#
# Steps:
#   1. discover.sh   - ping sweep, find live hosts     -> hosts.csv
#   2. macvendor.sh  - MAC address vendor lookup       -> vendors.csv
#   3. portscan.sh   - open ports + services           -> ports.csv
#   4. localports.sh - ports open on this machine      -> local_ports.csv
#   5. report.sh     - final CSV report + summary      -> network_report.csv, summary.txt

subnet=$1
ports=${2:-21,22,23,25,53,80,443,3389,8080}   # default: common ports
DIR=$(dirname "$0")                           # folder where the scripts are

# 1. Must run as root (nmap needs root to see MAC addresses)
if [ "$EUID" -ne 0 ]; then
    echo "Please run with sudo:  sudo $0 $*"
    exit 1
fi

# 2. nmap must be installed
if ! command -v nmap > /dev/null; then
    echo "nmap is not installed. Run:  sudo apt install nmap net-tools"
    exit 1
fi

# 3. No subnet given? Take it from the routing table.
#    "ip route" has a line like: 192.168.1.0/24 dev wlan0 proto kernel ...
if [ -z "$subnet" ]; then
    subnet=$(ip route | grep "proto kernel" | head -1 | awk '{print $1}')
    echo "Auto-detected subnet: $subnet"
fi

# 4. Check the subnet looks like a.b.c.d/nn
if ! echo "$subnet" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+/[0-9]+$'; then
    echo "Error: subnet must look like 192.168.1.0/24"
    exit 1
fi

# 5. Only allow private (home/office) networks
case "$subnet" in
    10.*|172.*|192.168.*) ;;
    *) echo "Error: $subnet is not a private network. Only scan networks you own."
       exit 1 ;;
esac

# 6. Make a new results folder for this scan, named by date and time
outdir="$DIR/results/$(date +%Y%m%d_%H%M%S)"
mkdir -p "$outdir"

echo
echo "== Network Scanner & Analyzer =="
echo "Subnet : $subnet"
echo "Ports  : $ports"
echo "Output : $outdir"
echo

# 7. Run each step. If a step fails, stop.
bash "$DIR/discover.sh"   "$subnet"           "$outdir/hosts.csv"               || exit 1
bash "$DIR/macvendor.sh"  "$outdir/hosts.csv" "$outdir/vendors.csv"             || exit 1
bash "$DIR/portscan.sh"   "$outdir/hosts.csv" "$outdir/ports.csv" "$ports"      || exit 1
bash "$DIR/localports.sh" "$outdir/local_ports.csv"
bash "$DIR/report.sh"     "$outdir/vendors.csv" "$outdir/ports.csv" "$outdir"   || exit 1

echo
cat "$outdir/summary.txt"
