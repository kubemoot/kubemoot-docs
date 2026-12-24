---
title: "Specialist gatherer"
weight: 3
description: "A Tooler with a small set of one system's tools: it reads live data and reports what the calls returned."
---
A **specialist gatherer** is a Tooler (`discussRole: tooler`). It takes one area of one
system, calls the tools it was given, and puts a finding on the table with a signal.

## When to choose it

Choose it when a tool server already covers the system and each kind of question maps to a
few of its tools. Choose a [terminal agent](../terminal-agent/) when the question needs a
program that filters or joins before the result reaches the model.

Split by question shape: workloads, nodes, and storage are three agents over one Kubernetes
tool server. Merge two agents that keep giving the same findings.

## Configuration

| Field | Value |
|-------|-------|
| `discussRole` | `tooler` |
| `work` | `gather` |
| `think` | `false` |
| `capabilities` | includes `tool-calling` |
| `enabledTools` | the few tools this area needs; write `server/tool` when two servers share a name |
| `description`, `triageSummary`, `domains` | what the coordinator and the reviewers match on |
| `workspace.access` | `write` when it fetches and hands off |

The tool server is an [MCPServer](../../reference/mcpserver-guide/) behind the crew's
[MCPGateway](../../reference/mcpgateway-guide/). Its ServiceAccount's RBAC decides what the
tools can read and change.

A Tooler's finding states what its calls found, followed by the stored results. Only the
`tooler` role passes raw tool output on in this way.

## Example

`k8s-nodes` from [`homelab-pilot-crew`](https://github.com/kubemoot/crews/tree/main/homelab-pilot-crew), abridged, with
`triageSummary` cut short:

```yaml
apiVersion: kubemoot.ai/v1alpha1
kind: Agent
metadata:
  name: k8s-nodes
  labels:
    kubemoot.ai/crew: homelab-pilot
spec:
  type: chat
  description: "Reads node capacity and allocatable, conditions, roles, labels, taints and versions, and which CRDs and API kinds the cluster serves."
  discussRole: tooler
  workspace:
    access: write
  work: gather
  think: false
  capabilities: [tool-calling, kubernetes]
  discussChannels: [kubernetes]
  domains: [kubernetes, k8s]
  triageSummary: "Answers how big the cluster and each node are and whether the nodes are healthy."
  promptRefs: [homelab-pilot-crew, findings, worker, k8s-nodes]
  enabledTools: [api_resources_list, resources_list, resources_get, events_list]
  maxTokens: 4096
```

## What Kubemoot does, and what you decide

Kubemoot discovers the tools, offers the agent only the ones it declares, stores each result
for the other agents of the discussion, and records the signals. You decide the split between
agents, the tools each one holds, and the access behind them. See
[MCP Tools](../../concepts/mcp-tools/).

## Limits and failure signals

- A Tooler whose declared tool is missing sends a `failure` signal without calling the model.
- A bare tool name that two servers offer is not given to the agent; the Agent's
  `ToolsResolved` condition names the servers.
- Tool choice gets less reliable as the list grows, so keep it small.
- A long listing fills the model's context, and a model that counts its rows can be wrong.
  Add a [calculator](../calculator/) or use a [terminal agent](../terminal-agent/).
