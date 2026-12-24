---
title: "Advisor"
weight: 4
description: "An Analyst that reviews what the gatherers found, with thinking on and optional reference documents."
---
An **advisor** is an Analyst (`discussRole: analyst`). It takes its turn in the review phase,
after the gatherers, and weighs their findings: it questions a reading, names what the
evidence does not support, or adds what its reference documents say.

## When to choose it

Choose it when a finding needs a second reader, or when reading the data takes domain
knowledge that the gatherers do not carry. Leave it out when questions end with a fact one
call returns: each advisor adds a model call.

## Configuration

| Field | Value |
|-------|-------|
| `discussRole` | `analyst` |
| `work` | `fact-check` when it checks findings; unset gives the same for an analyst |
| `think` | `true` |
| `capabilities` | includes `reasoning` |
| `domains` | the subjects that convene it |
| `workspace.access` | `read`, so it can read the stored results |
| `ragSources` | optional reference documents |
| `enabledTools` | optional: workspace reads, a [sandbox](../../concepts/code-sandbox/), or a few read tools |

An advisor that declares no `domains` reviews every discussion, unless the
[archetype](../../reference/crewarchetype/#review) says otherwise. The full rule is in
[who reviews](../../architecture/tooler-analyst-architecture/#who-reviews).

## Example

`curator` from [`oguide-crew`](https://github.com/kubemoot/crews/tree/main/oguide-crew) ranks
what the search agents found. It has no search tool. Abridged, with the triage prompt variable left out:

```yaml
apiVersion: kubemoot.ai/v1alpha1
kind: Agent
metadata:
  name: curator
  labels:
    kubemoot.ai/crew: oguide
spec:
  type: chat
  description: "Ranks catalog results by recency, depth, and audience, removes duplicate editions, and builds reading and learning paths. Has no search tool."
  discussRole: analyst
  workspace:
    access: read
  capabilities: [reasoning]
  think: true
  discussChannels: [library, general]
  domains: [ranking, comparison, recency, depth, audience, editions, learning-paths]
  triageSummary: "Ranks and compares O'Reilly search results by recency, depth, and audience, drops older editions, and builds reading and learning paths."
  promptRefs: [oguide-crew, catalog-grounding, response-style, curator, analyst-review-protocol]
  enabledTools: [workspace_head, workspace_tail, workspace_grep, workspace_query]
  maxTokens: 4096
  deployment:
    env:
      - name: KUBEMOOT_GATEWAY_ENABLED
        value: "true"
```

The `k8s-advisor` of `homelab-pilot-crew` adds documentation, and also holds a few read tools
and the compute sandbox so it can check a reported fact. Only the fields that differ are shown:

```yaml
spec:
  discussRole: analyst
  work: fact-check
  think: true
  domains: [kubernetes, k8s, helm]
  ragSources:
    - name: kubectl-reference
      topK: 2
    - name: helm-reference
      topK: 2
    - name: talos-reference
      topK: 2
    - name: kubernetes-concepts
      topK: 3
```

Each `ragSources` name is a [RAGSource](../../reference/ragsource-guide/) the crew declares.

## What Kubemoot does, and what you decide

Kubemoot chooses which advisors review from their domains, gives them the findings and the
stored results, and retrieves passages from their sources. You decide the domains, the
documents, and what the prompt tells the advisor to check.

## Limits and failure signals

- An advisor that is not convened says nothing. Check `domains` first.
- It does not gather for the first round. It can ask a gatherer to
  [recheck](../../concepts/consensus-model/) a doubted finding.
- An advisor with no source and no read tool judges from the findings and what its model
  already knows.
- An `enabledTools` list with none of its tools available produces a `failure` signal.
