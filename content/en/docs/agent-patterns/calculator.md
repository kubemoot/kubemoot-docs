---
title: "Calculator"
weight: 5
description: "An agent that computes counts, sums, and sorts with programs, over data other agents fetched."
---
A **calculator** is an Analyst whose work is `calculate`. It writes a short program over the
stored results and reports only what the program printed. The sandbox has no cluster access
and fetches nothing.

## When to choose it

Choose it when gatherers return listings and questions ask for totals, averages, orderings,
or unit conversions. A [terminal agent](../terminal-agent/) does the same arithmetic as it
reads, so a crew built on one may not need this.

## Configuration

| Field | Value |
|-------|-------|
| `discussRole` | `analyst` |
| `work` | `calculate` |
| `capabilities` | `reasoning`, `tool-calling` |
| `enabledTools` | `execute_code`, `validate_code`, and workspace reads |
| `workspace.access` | `readWrite` |
| `domains` | none, so it serves every subject |

The [code sandbox](../../concepts/code-sandbox/) is an MCPServer in compute mode, the
default. That page has the server, the sidecar that stages stored results, and the isolation
settings.

## Example

`compute` from [`homelab-pilot-crew`](https://github.com/kubemoot/crews/tree/main/homelab-pilot-crew), abridged, with
`triageSummary` cut short:

```yaml
apiVersion: kubemoot.ai/v1alpha1
kind: Agent
metadata:
  name: compute
  labels:
    kubemoot.ai/crew: homelab-pilot
spec:
  type: chat
  description: "Computes exact counts, totals, means, orderings, top-N and unit conversions with code, over data other agents fetched or the question states; it fetches nothing, so select it with the agents that fetch the data."
  discussRole: analyst
  workspace:
    access: readWrite
  work: calculate
  think: true
  capabilities: [reasoning, tool-calling]
  discussChannels: [kubernetes, observability, general]
  triageSummary: "Calculator for numbers other agents fetched. Its sandbox has no cluster API, no kubectl, no Prometheus, and no network."
  promptRefs: [homelab-pilot-crew, findings, compute]
  enabledTools: [execute_code, validate_code, workspace_head, workspace_tail, workspace_grep, workspace_query, workspace_list, workspace_describe]
  maxTokens: 4096
  deployment:
    env:
      - name: KUBEMOOT_GATEWAY_ENABLED
        value: "true"
```

Its coordinator names it in `KUBEMOOT_DISCUSS_ALWAYS_CANDIDATE_AGENTS`, so the coordinator
can pick it for a question in any domain:

```yaml
spec:
  deployment:
    env:
      - name: KUBEMOOT_DISCUSS_ALWAYS_CANDIDATE_AGENTS
        value: "compute,internet-search"
```

## What Kubemoot does, and what you decide

Kubemoot stores each tool result and stages the named ones for a program. It convenes a
calculator that declares no domains when the coordinator selected it or when the findings
hold a calculation to check. You decide, in its prompt, that it reports only numbers a
program printed, and you check that in
[fitness functions](../../fitness/kubemoot-crew-fitness-functions/). The runtime does not
enforce it.

## Limits and failure signals

- It works only on numbers in the question or in the stored results, so the coordinator has to
  select a gatherer with it.
- The sandbox's Python has the standard library only.
- Each run has a time limit and capped output.
- Under a runtime that blocks user namespaces, every run fails; see
  [what a program can see](../../concepts/code-sandbox/#what-a-program-can-see-of-the-workspace).
