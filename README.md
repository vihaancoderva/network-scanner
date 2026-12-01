# Network Scanner & Analyzer (CS2106 Project 3)

A bash tool that scans a local network: finds live hosts (ping sweep), looks up
who made each device from its MAC address, scans for open ports, detects the
services running on them (SSH, HTTP, ...), and exports everything to CSV.

## Setup (Ubuntu / WSL)

```bash
sudo apt install nmap net-tools
chmod +x *.sh
```

## Usage

```bash
sudo ./scanner.sh                              # auto-detect subnet, scan common ports
sudo ./scanner.sh 192.168.1.0/24               # choose the subnet
sudo ./scanner.sh 192.168.1.0/24 22,80,443     # choose the ports too
```

Results go into `results/<date_time>/`.

## Files

| Script | What it does | Tools used | Output |
|--------|--------------|------------|--------|
| `scanner.sh` | Main script: checks input, runs the other scripts in order | `if`, `case`, `grep -E` | |
| `discover.sh` | Ping sweep: finds which IPs are online and their MAC addresses | `nmap -sn`, `awk` | `hosts.csv` |
| `macvendor.sh` | Looks up the manufacturer from the first 6 hex digits of the MAC | `while read`, `tr`, `cut`, `grep` | `vendors.csv` |
| `portscan.sh` | Finds open ports and the service on each one | `nmap -sV`, `awk` | `ports.csv` |
| `localports.sh` | Shows ports open on this machine | `netstat`, `awk` | `local_ports.csv` |
| `report.sh` | Joins everything into one CSV, labels SSH/HTTP/HTTPS, writes a summary | `grep`, `case`, `sort`, `uniq -c` | `network_report.csv`, `summary.txt` |

## WSL note

By default WSL2 has its own virtual network (172.x.x.x), so it only sees your
Windows PC. To scan your real Wi-Fi, add this to `C:\Users\<you>\.wslconfig`,
then run `wsl --shutdown` and reopen Ubuntu:

```
[wsl2]
networkingMode=mirrored
```

## Ethics

Only scan networks you own or have permission to scan. The script refuses
anything that isn't a private network range (10.x, 172.x, 192.168.x).
