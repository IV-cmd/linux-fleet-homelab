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

## Honest limits

- This is practice infrastructure, not production: no backups, no redundancy,
  one host that everything depends on.
- The lab password is published in this repo on purpose; the machines are
  unreachable outside the host's private NAT network. Never reuse it anywhere.
- Prometheus retention and Grafana storage are small on purpose.
