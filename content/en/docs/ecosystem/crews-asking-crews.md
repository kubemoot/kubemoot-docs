---
title: "Crews asking crews"
weight: 40
description: "Turn on crews asking each other in a Moot: set spec.peers and list the pairs."
---

A question sometimes crosses domains: one crew finds a problem that another crew can read in a graph. Crews of one Moot can ask each other, and the Moot's owner decides which crews may call which.

## Turn it on

Peer calls are off. Turn them on in the Moot's `spec.peers` and list each pair, one direction at a time:

```yaml
apiVersion: kubemoot.ai/v1alpha1
kind: Moot
metadata:
  name: pilot
spec:
  peers:
    enabled: true
    calls:
      - from: homelab
        to: [grafana, cluster]
```

`homelab` may now call `grafana` and `cluster`. Nothing that is not listed is allowed. `maxDepth` and `maxCallsPerThread` bound the chain and the calls one thread makes. An edit applies to the next call and stops nothing that runs.

The calling crew's agents reach the other crew with the `ask_crew` tool, which goes through the Moot's door as the person who asked.

## Read more

- [Crews as Peers](../../concepts/crews-as-peers/): the path through the door, the person's own rule, the depth and cycle limits, the lineage, and what a refusal looks like.
- [Moot reference](../../reference/moot/#peers): every `spec.peers` field.
