# Killing a node does not reschedule pods fast

**Date:** 2025-02-18 (deliberate drill: stopped k3s-agent on node3)
**Type:** deliberate breakage drill, everything recovered

## What I did

`systemctl stop k3s-agent` on node3, then watched from node1.

## What actually happened, in order

| time | observation |
|---|---|
| 0:00 | agent stopped. node3 still shows Ready. |
| 0:40 | node3 flips to NotReady (kubelet heartbeats time out). |
| 0:40–5:00 | node3 NotReady. Its pod still shows Running. Nothing replaces it. |
| ~5:00 | pod eviction: the pod is terminated and a replacement is created on node1 or node2. |

Service impact in practice: partial. The container on node3 was still running
because stopping the agent does not stop the containers — so some traffic
still got answers. In a real failure (kernel panic, power) the container dies
with the node, and those 5 minutes are a real outage for anything pinned
there.

## Why it works this way

Pods are born with a 300-second toleration of the `not-ready` and
`unreachable` taints (`kubectl get pod -o jsonpath={.spec.tolerations}` shows
it). When the node stops heartbeating, the controller adds the taint, and the
pod's own toleration is the countdown. Kubernetes deliberately waits because
most node failures are transient network partitions, and rescheduling
stateful things on a partition makes split-brain. High availability is a
dial, not a switch: faster eviction means more false failovers — you can tune
it per-pod by changing `tolerationSeconds`.

## What I took away

- "Running" in kubectl means "the control plane last heard it was running".
  On a partitioned node it is a lie up to 5 minutes old.
- 3 replicas spread across 3 nodes hid the failure from users only because
  the service kept 2 healthy endpoints. That is the actual point of replicas.
- Recovery: restarting the agent made node3 Ready again and the cluster
  rebalanced nothing — the replacement pod stayed where it landed. Kubernetes
  heals up, not back.
