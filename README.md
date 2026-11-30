# Network Scanner & Analyzer (CS2106 Project 3)

A bash tool that scans a local network: finds live hosts, looks up the
manufacturer of each device from its MAC address, scans for open ports,
identifies the services (SSH, HTTP, ...) and exports everything to CSV.

## Setup (Ubuntu / WSL)

```bash
sudo apt update
sudo apt install nmap arp-scan net-tools
chmod +x *.sh
```

## Usage

```bash
sudo ./scanner.sh                      # auto-detect your subnet, scan top 100 ports
sudo ./scanner.sh -s 192.168.1.0/24    # choose the subnet
sudo ./scanner.sh -p 22,80,443 -f      # only these ports, fast mode (no version detection)
./scanner.sh -h                        # help
```

`sudo` matters: without root, nmap can't read MAC addresses, so the vendor
lookup has less to work with.

## How it works

| Step | Script | What it does | Output |
|------|--------|--------------|--------|
| 1 | `discover.sh` | Ping sweep. As root it uses `arp-scan` (ARP finds devices that block ping); otherwise `nmap -sn` plus `ip neigh` for MACs | `hosts.csv` (ip,mac) |
| 2 | `macvendor.sh` | First 3 bytes of the MAC (the OUI) are looked up in nmap's offline vendor database with a two-file `awk` join. Detects randomized phone MACs | `vendors.csv` (ip,mac,vendor) |
| 3 | `portscan.sh` | `nmap -sV` on all live hosts; grepable output (`-oG`) parsed with `awk` | `ports.csv` (ip,port,protocol,service,version) |
| 4 | `localports.sh` | Services listening on *this* machine via `netstat` (or `ss`) | `local_ports.csv` |
| 5 | `report.sh` | Joins hosts + ports, labels each port SSH / HTTP / HTTPS / Other, writes a summary | `network_report.csv`, `summary.txt` |

`scanner.sh` checks inputs (subnet format, private range only unless `-y`,
nmap installed), creates `results/<date_time>/` and runs the steps in order.
Each module also runs on its own, e.g. `./portscan.sh hosts.csv ports.csv 22,80`.

## WSL note

By default WSL2 sits behind its own virtual network (a 172.x.x.x subnet), so
auto-detect will scan that instead of your Wi-Fi. To scan your real LAN either
run on a real Linux machine/VM, or turn on mirrored networking: put this in
`C:\Users\<you>\.wslconfig`, then run `wsl --shutdown` and reopen Ubuntu:

```
[wsl2]
networkingMode=mirrored
```

## Ethics

Only scan networks you own or have permission to scan. The script refuses
public IP ranges unless `-y` is given.
