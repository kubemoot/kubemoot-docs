---
title: "Coordinator"
weight: 2
description: "The agent that chooses who takes a question, briefs them, and writes the one answer the person reads."
---
A **coordinator** receives the question, chooses the subcommittee from the crew's resumes,
briefs it, and writes the answer from what its members found. This is the flow of the
[`panel` archetype](../../concepts/archetypes/), the one Kubemoot ships.

## When to choose it

A crew on the `panel` archetype has one coordinator. A coordinator with no other agent is a
complete crew: it answers directly. Add specialists when the crew needs live data, a check of
a finding, or a second domain.

## Configuration

| Field | Value |
|-------|-------|
| `discussRole` | `coordinator` |
| `work` | `answer` |
| `capabilities` | what writing and choosing need, such as `reasoning` |
| `discussChannels` | every channel the crew uses |
| `enabledTools` | none |
| `promptRefs` | the crew's `CREW.md` module and the coordinator's own |

The operator turns the coordinator's discussion logic on from the role. The shipped crews
also set `KUBEMOOT_GATEWAY_ENABLED=false`, so the coordinator's model calls carry no tools.

## Example

From [`homelab-shell-crew`](https://github.com/kubemoot/crews/tree/main/homelab-shell-crew), abridged. The
chart also sets `KUBEMOOT_DISCUSS_TOOLER=false`, which the operator already sets from the
role:

```yaml
apiVersion: kubemoot.ai/v1alpha1
kind: Agent
metadata:
  name: shell-coordinator
  labels:
    kubemoot.ai/crew: homelab-shell
spec:
  type: chat
  description: "Briefs the shell agent with what a question needs to know and writes the answer from what the shell's programs returned."
  discussRole: coordinator
  work: answer
  capabilities: [tool-calling, reasoning]
  discussChannels: [kubernetes, observability, general]
  promptRefs: [homelab-shell-crew, shell-coordinator]
  think: false
  maxTokens: 4096
  deployment:
    env:
      - name: KUBEMOOT_GATEWAY_ENABLED
        value: "false"
      - name: KUBEMOOT_DISCUSS_SYNTHESIS_TIMEOUT_SECONDS
        value: "180"
      - name: KUBEMOOT_MODEL_TIMEOUT
        value: "300s"
```

The two timeouts are safety limits for slow model calls. A reasoning model that thinks first
can spend all of `maxTokens` before it writes an answer, so this crew sets `think: false`.

## What Kubemoot does, and what you decide

Kubemoot publishes each agent's resume to the coordinator, runs the phases, tracks the
[signals](../../concepts/signals-and-protocol/), convenes reviewers, and closes the thread.
You decide what the coordinator's prompt says about briefing and answering, and you write the
resumes it chooses from. [Compose a Crew](../../user-guides/compose-a-crew/) covers both.

## Limits and failure signals

- The coordinator writes from the findings. With no coverage of a domain, its answer can only
  say what it could not get.
- A vague resume leads to the wrong subcommittee.
- When agents report `failure`, the answer ends with a note that names what is missing.
- More than one replica needs the coordinator lease; see
  [Leases and more than one replica](../../concepts/signals-and-protocol/#leases-and-more-than-one-replica).
