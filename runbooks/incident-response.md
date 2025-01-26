# Incident drills

The lab exists to break things safely. The drill:

1. Pick a break from the list (or invent one).
2. Do not look at the fix. Detect the failure the way a user or the
   monitoring would.
3. Diagnose from symptoms only: logs, metrics, network tools.
4. Fix it, then write the incident note in `docs/incidents/`:
   symptom, cause, fix, prevention.

## Break menu

| Break | How | What it teaches |
|---|---|---|
| DNS failure | stop dnsmasq on the host | how much depends on name resolution |
| Full disk | `fallocate -l` a big file on web1 | disk alerts, resizing, cleanup |
| Cert expiry | let a self-signed cert expire | TLS errors look nothing like cert errors |
| Dead k3s node | `virsh destroy node3` | node draining, pod eviction, recovery |
| Locked-out user | break sudoers on web1 | recovery without ssh root |
| Memory pressure | run a memory hog on node2 | OOM killer, alerts, eviction |
