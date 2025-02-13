# Pods could not talk across nodes

**Date:** 2025-02-13 (found while deploying the first app)
**Severity:** cluster-wide — the service worked only when traffic happened
to land on the same node as the pod

## Symptom

The demo service answered about one request in three through its NodePort.
Curling a pod IP on another node timed out; same-node pod IPs worked.

## Diagnosis

Two wrong guesses died first:

1. The vxlan port was missing — no, `8472/udp` was open on every node.
2. The image was missing — no, pods were Running everywhere; this was pure
   networking.

The actual mechanism: flannel encapsulates pod traffic in vxlan. The outer
packet (udp 8472) *is* input to the host and the firewall rule covers it. But
after decapsulation, the inner packet is **forwarded** through the host's
network stack, and firewalld's default forward policy drops it. Same-node
traffic never leaves the container bridge, which is why it worked.

Fix: trust the pod network: `firewall-cmd --zone=trusted --add-source=10.42.0.0/16`.
The inner packets then pass, and cross-node traffic works.

## Prevention

- "the port is open" is not the same as "the traffic flows". Input vs forward
  is the difference.
- When an intermittent network fault correlates with *which node*, think
  encapsulation and forwarding before thinking ports.
- The debugging command that cracked it: curl the pod IPs directly, bypassing
  the service. Service-level testing hid which hop was broken.

## Appendix: the image-name trap

Same deployment, different failure: pods started in `ImagePullBackOff` even
though the image was imported into containerd on every node. Cause: podman
tagged the build `lab-demo:v1`, which `ctr` stores as `localhost/lab-demo:v1`,
while kubernetes interprets bare `lab-demo:v1` as `docker.io/library/lab-demo:v1`
and tries to pull it from the internet. Fix: reference the full
`localhost/lab-demo:v1` in the deployment. A name is a name is not a name.
