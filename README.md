# linux-fleet-homelab

A self-hosted server room in miniature: a fleet of AlmaLinux VMs on one Linux
host, network-booted and self-installing, configured with Ansible, monitored
with Prometheus/Grafana/Loki, and running a 3-node Kubernetes (k3s) cluster.

Everything lives in Git: network definitions, PXE boot files, Kickstart,
playbooks, monitoring config, Kubernetes manifests, automation scripts,
runbooks, and incident notes from deliberate breakage practice.

## Layout

```text
network/      libvirt network XML, PXE boot configuration (TFTP)
kickstart/    unattended AlmaLinux install definition
ansible/      inventory and playbooks for the whole fleet
monitoring/   Prometheus, Grafana, Loki, alert rules
k3s/          cluster setup and application manifests
scripts/      automation: patch-and-reboot, user onboarding, lab setup
runbooks/     how to operate and repair the lab
docs/         architecture notes and incident writeups
```

## The fleet

| VM    | Address          | Role                              | RAM   |
|-------|------------------|-----------------------------------|-------|
| infra | 192.168.100.10   | monitoring: Prometheus, Grafana, Loki | 2 GB |
| node1 | 192.168.100.11   | k3s server                        | 1.5 GB |
| node2 | 192.168.100.12   | k3s agent                         | 1 GB  |
| node3 | 192.168.100.13   | k3s agent                         | 1 GB  |
| web1  | 192.168.100.14   | general-purpose practice machine  | 1 GB  |

Every VM PXE-boots off the network and installs AlmaLinux 9.5 from
`kickstart/ks.cfg` with no questions asked. Fixed DHCP leases give each
machine its name and address before it even has a disk.

## Host setup

One Linux host with KVM, 8+ cores and 16+ GB RAM. `scripts/setup-lab.sh`
installs the virtualization stack, defines the network, copies the PXE boot
files, and creates the empty VMs. From then on, a VM that has never existed
before can be created empty and will install itself.

## Architecture

```mermaid
flowchart TB
    subgraph host["Linux host — KVM / libvirt"]
        net["labnet 192.168.100.0/24<br/>NAT outbound · dnsmasq: DHCP+DNS+PXE"]
        subgraph fleet["the fleet — PXE-installed AlmaLinux VMs"]
            infra["infra .10<br/>monitoring"]
            node1["node1 .11<br/>k3s server"]
            node2["node2 .12<br/>k3s agent"]
            node3["node3 .13<br/>k3s agent"]
            web1["web1 .14<br/>practice machine"]
        end
    end

    net --- fleet
    infra -. scrapes every 15s .-> node1 & node2 & node3 & web1
    node1 & node2 & node3 & web1 -. promtail pushes logs .-> infra
    node1 <-. k3s token .-> node2 & node3
```

## How a machine is born

```mermaid
sequenceDiagram
    participant VM as empty VM
    participant DNS as dnsmasq
    participant TFTP as tftp (host)
    participant WWW as kickstart server
    participant RH as AlmaLinux mirror

    VM->>DNS: DHCP discover
    DNS-->>VM: fixed lease + "fetch pxelinux.0 from .1"
    VM->>TFTP: pxelinux.0, ldlinux.c32, pxelinux.cfg/default
    VM->>TFTP: vmlinuz + initrd
    VM->>WWW: GET ks.cfg
    VM->>RH: install.img (~890 MB into RAM tmpfs)
    Note over VM: anaconda partitions, installs,<br/>sets hostname from reverse DNS
    VM->>VM: reboot — hd boots first, install done
```

## How monitoring flows

```mermaid
flowchart LR
    subgraph every machine
        ne["node_exporter :9100"]
        pt["promtail"]
    end
    ne -- "scraped (pull, 15s)" --> prom["prometheus :9090"]
    pt -- "journal logs (push)" --> loki["loki :3100"]
    prom -- evaluates --> rules["alert rules<br/>up==0, disk, memory, clock"]
    prom & loki -- queries --> graf["grafana :3000<br/>fleet overview dashboard"]
```

## The whole picture

```text
host (one Linux machine, KVM + libvirt)
└── labnet 192.168.100.0/24, NAT outbound, dnsmasq does DHCP/DNS/PXE
    ├── infra .10 ── prometheus :9090, grafana :3000, loki :3100
    │                  ▲scrapes        ▲dashboards      ▲logs
    ├── node1 .11 ── k3s server  ──────┼────────────────┤
    ├── node2 .12 ── k3s agent   ── node_exporter everywhere ──┤
    ├── node3 .13 ── k3s agent   ── promtail everywhere ───────┘
    │      └── lab-demo app: 3 replicas, NodePort :30080
    └── web1  .14 ── practice machine: break me first
```

## Operate

- `scripts/verify-fleet.sh` — one command: is the fleet alive and correct?
- `scripts/patch-and-reboot.sh` — rolling patch of every machine, rebooting
  the ones that need it one at a time
- `scripts/onboard-user.sh` — add a user everywhere with their ssh key
- `runbooks/rebuild-vm.md` — wipe and reinstall any VM in minutes
- `runbooks/incident-response.md` — the drill for breaking and fixing things
- `docs/incidents/` — what actually broke, and what each break taught
- `docs/baseline-hardening.md` — SELinux, ssh, sudo, firewalld, chrony proof

## Proof it works

All screenshots are live captures, not mockups.

**Grafana fleet overview** — CPU, memory, disk and network for all five machines, live:

![Grafana fleet overview](docs/screenshots/grafana-fleet-overview.png)

**Prometheus targets** — every node exporter up, scrape latency in milliseconds:

![Prometheus targets](docs/screenshots/prometheus-targets.png)

**Prometheus alerts** — the rule set evaluating continuously (all quiet after the clock incident cleared):

![Prometheus alerts](docs/screenshots/prometheus-alerts.png)

**The k3s demo app answering** — `hello from lab-demo-78d9db6ff5-kqwzf`: one of three replicas, load-balanced across the 3-node cluster through a NodePort:

![k3s app](docs/screenshots/k3s-app.png)

## Measured numbers

Everything below was measured on the running lab, not estimated.

| Measurement | Value |
|---|---|
| Wipe + reinstall one VM, zero interaction | ~6 minutes |
| Fleet smoke test (ssh + dns + OS on 5 machines) | ~10 seconds |
| Rolling fleet patch | 9.5 → 9.9 per machine, reboots only where needed |
| Memory: infra (prometheus + grafana + loki) | 541 MB of 1.7 GB |
| Memory: node1 (k3s control plane) | 773 MB of 1.2 GB |
| Memory: node2/node3 (k3s agents) | 499 / 412 MB of 768 MB |
| Prometheus active series for the whole fleet | ~3,900 |
| Scrape duration per node exporter | 10–30 ms |
| Alert detection latency | one scrape interval (15 s) + `for:` window |
| Pod rescheduling after node loss | ~5 minutes (the pods' default 300 s toleration of the not-ready taint) |
| RAID 5 rebuild speed, unthrottled loopbacks | ~300 MB/s — a 1 GB array in ~5 s |
| RAID 5 rebuild window throttled to 1 MB/s | `finish=15.0min` — the real exposure shape |
| RAID 5 second failure mid-rebuild | array `broken`, reads EIO, data unrecoverable even after the disk returned |
| Backup restore test, local copy | checksum identical to live file |
| Backup restore test, off-box copy on host | 27 files restored, sha256 matched infra exactly |
| Backup snapshots in each repo | 5 and 5 — the nightly copy is keeping pace |
| Alerts delivered to the sink | 23 entries in `/var/log/alerts.jsonl` (test drills included) |
| Clock error after 3-day host suspend | 268,677 s slow; one `chronyc makestep` → nanoseconds |
| CI wall time for all four linters | ~30 s per push |

k3s passes the same conformance tests as upstream Kubernetes; the 1 GB agent
VMs run it comfortably because the whole control plane is one binary.

## Since the first pass: hardening, Puppet, hardware drills, alert routing, secrets, backups

- **Baseline hardening evidence** — SELinux enforcing, firewalld zones, LVM
  layout, sudo and ssh hardening, chrony: [docs/baseline-hardening.md](docs/baseline-hardening.md),
  with real command output. The ssh hardening itself was a debugging story:
  el9 loads `sshd_config.d` before the main file and first match wins, so
  hardening written into `sshd_config` was silently losing.
- **Puppet alongside Ansible** — web1 and node3 run the puppet agent against
  [puppet/fleet.pp](puppet/fleet.pp); the comparison writeup is
  [docs/ansible-vs-puppet.md](docs/ansible-vs-puppet.md).
- **Hardware health** — RAID 1 and RAID 5 failure/rebuild drills on web1
  (incidents 008 and 010), a VirtualBMC `ipmitool power cycle` drill
  (incident 009), smartctl/smartd notes, and a disk-failure runbook.
  Incident 010 is the one to read: the second disk failure during a RAID 5
  rebuild is demonstrated to permanent data loss, including the part where
  mdadm *refuses* to let you do it administratively and the drill needs real
  error injection.
- **Podman quadlet** — [quadlet/labclock.container](quadlet/labclock.container)
  runs under a systemd user service on web1 with linger enabled.
- **Alertmanager routing** — alerts route to a webhook receiver writing
  `/var/log/alerts.jsonl`, proven end-to-end by stopping an exporter and
  reading the delivered payload. **The receiver is a stand-in; the routing is
  real.** It is not PagerDuty-ready: swap the webhook URL for a real receiver
  and the routing carries over unchanged.
- **Secrets** — [ansible/group_vars/secrets.yml](ansible/group_vars/secrets.yml)
  is AES256 vault-encrypted in the repo; the restic password lives there and
  in `/root/.restic-password` on infra, nowhere else.
- **Backups** — nightly restic backup on infra, copied off-box to a second
  repo on the host over sftp. Both copies restore-tested (checksums in
  [runbooks/backup-restore.md](runbooks/backup-restore.md)).
- **CI** — every push runs shellcheck, ksvalidator, ansible-lint and
  puppet-lint. The first run caught 27 violations in my own playbooks.

## Honest limits

- The backups' off-box copy is still inside the same building (the lab host).
  A real setup adds a third copy off-site or in a cloud bucket — the mechanism
  is one more `restic copy` line.
- The alert receiver is a demo python sink, not email or PagerDuty. The
  routing structure is real, the endpoint is a stand-in.
- Host suspend/resume is a recurring fault injector (incidents 007 and 011):
  clocks on the VMs do not step after a suspend because chrony only steps at
  startup. `chronyc makestep` is the manual fix.
- One host that everything depends on; no redundancy at the host level.
- The lab password is published in this repo on purpose; the machines are
  unreachable outside the host's private NAT network. Never reuse it anywhere.
- Prometheus retention and Grafana storage are small on purpose.
