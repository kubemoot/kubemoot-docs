---
title: "Researcher"
weight: 6
description: "An agent that adds outside context, such as web search results, without settling the question."
---
A **researcher** (`discussRole: researcher`) adds advisory input to the answer. Its
agreement does not count toward settling the thread or toward covering a
[capability gap](../onboarding-agent/).

## When to choose it

Choose it for sources that inform an answer and cannot decide it: web search, release notes,
other projects' documentation. Use a [specialist gatherer](../specialist-gatherer/) for the
system the crew is about.

## Configuration

| Field | Value |
|-------|-------|
| `discussRole` | `researcher` |
| `work` | `gather` |
| `capabilities` | includes `tool-calling` |
| `enabledTools` | the search and fetch tools |
| `egress` | with [network policies](../../concepts/network-policies/) on, the destinations it and its tool server may reach |

## Example

`internet-search` from [`homelab-pilot-crew`](https://github.com/kubemoot/crews/tree/main/homelab-pilot-crew), abridged:

```yaml
apiVersion: kubemoot.ai/v1alpha1
kind: Agent
metadata:
  name: internet-search
  labels:
    kubemoot.ai/crew: homelab-pilot
spec:
  type: chat
  description: "Searches the web for outside documentation, releases and tools the crew's own systems cannot tell."
  discussRole: researcher
  workspace:
    access: write
  work: gather
  capabilities: [tool-calling]
  discussChannels: [kubernetes, observability, proxmox, general]
  triageSummary: "Searches the internet for outside documentation, release notes, other tools and known problems, for technologies the crew's own agents cannot read."
  promptRefs: [homelab-pilot-crew, findings, worker, internet-search]
  enabledTools: [search, fetch_content]
  maxTokens: 4096
```

The same chart declares the `web-search-mcp` server that offers `search` and `fetch_content`.
It needs a route to the internet and no cluster credentials.

## What Kubemoot does, and what you decide

Kubemoot keeps a researcher's signals apart when it judges whether the thread has settled.
You decide which sources it may reach and how its prompt treats what it reads.

## Limits and failure signals

- Fetched pages are untrusted text that reaches the crew's models. Read the
  [Crew threat model](../../concepts/crew-threat-model/) before you add one.
- A search sends words taken from the question to an outside service.
- An answer only the researcher supports is still a gap in the crew's coverage.
