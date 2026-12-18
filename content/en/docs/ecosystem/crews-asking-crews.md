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

## Who decides

Two checks decide, and both must pass:

- The Moot's policy: `spec.peers` is on and lists the pair, and the call stays within `maxDepth`, `maxCallsPerThread` and the chain without a repeated crew.
- The callee's asker rule: the door applies the second crew's rule to the person who asked, with the same check a direct ask meets. A person who may not ask the second crew does not reach it through the first. The calling crew reads the refusal as a message and answers with what it has.

The call is a new thread in the person's conversation, so stop, pause, resume, delete and export reach every crew's thread of it.

## Incognito conversations

A conversation asked incognito is incognito on the second crew. The door gives the callee no person scope, so the callee reads and writes nothing about the person in memory.

## What the door stores

The door keeps who asked while the conversation has an open thread: the hashed person id, whether the conversation is incognito, and when the person's token expires. It stores no issuer, subject, groups, credential or question text, and deletes the record when the crew's last thread of the conversation closes or the conversation is erased.

## After a restart

A restarted door reads those records again, but a hash and an expiry cannot show that the person may still use the crew. On a door that verifies callers, a call made from a resumed record is refused, and the person asks once more: the new question brings a fresh token and is checked in full. A door that verifies no one resumes the call.

## Read more

- [Crews as Peers](../../concepts/crews-as-peers/): the path through the door, the person's own rule, the depth and cycle limits, the lineage, and what a refusal looks like.
- [Moot reference](../../reference/moot/#peers): every `spec.peers` field.
