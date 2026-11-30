#!/usr/bin/env bash
# scanner.sh - Network Scanner & Analyzer (main script)
# Runs the whole pipeline:
#   1. discover.sh   ping sweep        -> hosts.csv     (ip,mac)
#   2. macvendor.sh  vendor lookup     -> vendors.csv   (ip,mac,vendor)
#   3. portscan.sh   ports + services  -> ports.csv     (ip,port,protocol,service,version)
#   4. localports.sh this machine      -> local_ports.csv
#   5. report.sh     final CSV + summary
#
# Usage: sudo ./scanner.sh [-s subnet] [-p ports] [-o outdir] [-f] [-y] [-h]

set -u
DIR="$(cd "$(dirname "$0")" && pwd)"    # folder this script lives in

usage() {
    cat <<EOF
Usage: sudo $0 [options]

  -s SUBNET   subnet to scan, e.g. 192.168.1.0/24 (default: auto-detect)
  -p PORTS    ports to scan, e.g. 22,80,443 or 1-1024 (default: top 100)
  -o DIR      output folder (default: results/<date_time>)
  -f          fast mode: skip service version detection
  -y          allow scanning a non-private (public) range
  -h          show this help

Run with sudo for MAC addresses and vendor lookup.
Only scan networks you own or have permission to scan.
EOF
}

# Turn "192.168.1.37/24" into the network address "192.168.1.0/24"
to_network() {
    local ip=${1%/*} bits=${1#*/} a b c d
    IFS=. read -r a b c d <<< "$ip"
    local n=$(( (a << 24) | (b << 16) | (c << 8) | d ))
    local mask=$(( (0xFFFFFFFF << (32 - bits)) & 0xFFFFFFFF ))
    n=$(( n & mask ))
    echo "$(( n >> 24 & 255 )).$(( n >> 16 & 255 )).$(( n >> 8 & 255 )).$(( n & 255 ))/$bits"
}

# Find the subnet of the network interface that the default route uses
detect_subnet() {
    local iface cidr
    iface=$(ip route show default 2>/dev/null | awk '{ print $5; exit }')
    [[ -z "$iface" ]] && return 1
    cidr=$(ip -o -f inet addr show "$iface" | awk '{ print $4; exit }')
    [[ -z "$cidr" ]] && return 1
    to_network "$cidr"
}

# --- read options ---
subnet="" ports="" outdir="" fast="" force=""
while getopts "s:p:o:fyh" opt; do
    case $opt in
        s) subnet="$OPTARG" ;;
        p) ports="$OPTARG" ;;
        o) outdir="$OPTARG" ;;
        f) fast="fast" ;;
        y) force=1 ;;
        h) usage; exit 0 ;;
        *) usage; exit 1 ;;
    esac
done

# --- checks ---
if ! command -v nmap >/dev/null 2>&1; then
    echo "Error: nmap is not installed. Install it with:  sudo apt install nmap arp-scan net-tools" >&2
    exit 1
fi

if [[ -z "$subnet" ]]; then
    subnet=$(detect_subnet) || { echo "Error: could not detect subnet, use -s" >&2; exit 1; }
    echo "Auto-detected subnet: $subnet"
fi

# Validate the format: a.b.c.d/nn
if ! [[ "$subnet" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}/([0-9]|[12][0-9]|3[0-2])$ ]]; then
    echo "Error: subnet must look like 192.168.1.0/24" >&2
    exit 1
fi
subnet=$(to_network "$subnet")

# Safety: only private address ranges unless -y is given
if ! [[ "$subnet" =~ ^(10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.) ]] && [[ -z "$force" ]]; then
    echo "Error: $subnet is not a private network range. Use -y only if you have permission." >&2
    exit 1
fi

bits=${subnet#*/}
if (( bits < 22 )); then
    echo "Warning: /$bits is a large range ($(( 2 ** (32 - bits) )) addresses) - this may take a long time."
fi

if [[ $EUID -ne 0 ]]; then
    echo "Note: not running as root - MAC addresses may be missing. Use sudo for full results."
fi

outdir="${outdir:-$DIR/results/$(date +%Y%m%d_%H%M%S)}"
mkdir -p "$outdir"

# --- run the pipeline ---
echo
echo "== Network Scanner & Analyzer =="
echo "Subnet : $subnet"
echo "Output : $outdir"
echo

start=$SECONDS
bash "$DIR/discover.sh"   "$subnet"              "$outdir/hosts.csv"                        || exit 1
bash "$DIR/macvendor.sh"  "$outdir/hosts.csv"    "$outdir/vendors.csv"                      || exit 1
bash "$DIR/portscan.sh"   "$outdir/hosts.csv"    "$outdir/ports.csv" "$ports" "$fast"       || exit 1
bash "$DIR/localports.sh" "$outdir/local_ports.csv"
bash "$DIR/report.sh"     "$outdir/vendors.csv"  "$outdir/ports.csv" "$outdir"              || exit 1

echo
cat "$outdir/summary.txt"
echo
echo "Done in $(( SECONDS - start ))s. Results are in: $outdir"
