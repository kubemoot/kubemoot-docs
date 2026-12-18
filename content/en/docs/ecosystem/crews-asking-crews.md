---
title: "Crews asking crews"
weight: 40
description: "How one crew of a Moot asks another: off by default, listed pairs, the ask_crew tool, the crew's projected token, depth and cycle limits, and what the lineage keeps."
---

A question sometimes crosses domains: the cluster crew finds a problem that the Grafana crew can read in a graph. Crews of one Moot can ask each other, the way a person asks a colleague. Kubemoot keeps the path narrow, and the Moot's owner decides which crews may call which.

## What you set

Peer calls are off. The Moot turns them on in `spec.peers` and lists each pair, one direction at a time (the [Moot reference](../../reference/moot/#peers) has every field):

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

`homelab` may call `grafana` and `cluster`. Nothing that is not listed is allowed, and a crew never calls itself. `maxDepth` (default 2) and `maxCallsPerThread` (default 4) bound the chain and the calls one thread makes. An edit applies to the next call and stops nothing that runs.

## How a call travels

The calling crew's agent uses the `ask_crew` tool of the crew liaison. The call goes to the Moot's door, not over the bus, so no crew holds a right to publish into another crew's request subject.

- **The crew's own credential.** The agent presents a short-lived ServiceAccount token projected for the door's audience (`kubemoot-peers/<namespace>`), set up by an `MCPServer` that declares `registry.projectedToken`. No static secret is stored.
- **The person stays the asker.** The call is a new thread in the caller's conversation, asked as the person who owns it. The callee's own rule about who may ask applies to that person, so a person who may not ask the callee does not reach it through another crew.
- **The answer is a message.** The door puts one `peer_answer` into the caller's thread: the callee's answer, or the reason for a refusal. The caller weighs it as evidence from another crew, with the crew named as its source.

## Limits and what the lineage keeps

The door refuses a call when the callee is already in the chain (a cycle), when the chain would pass `maxDepth`, or when the thread has made `maxCallsPerThread` calls. No clock decides any of it: a call lives as long as the caller's thread, and ends with its answer, a refusal, the callee crew becoming unready, or the caller's thread ending.

The door writes a lineage record for each call: the conversation, the caller crew and thread, the callee, the chain of crews and the outcome. It holds no question text and no person. A stop, pause, resume, export or delete of the conversation follows the lineage to the threads of every crew in it.

## Where to read more

- [Crews as Peers](../../concepts/crews-as-peers/): the concept page, with the door's checks in full.
- [Moot reference](../../reference/moot/): `spec.peers` and the Moot's status.
- [Archetypes](../../concepts/archetypes/): how the discussion runs inside each crew.
