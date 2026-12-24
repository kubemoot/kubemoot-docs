---
title: "Terminal agent pattern"
linkTitle: "Terminal agent"
weight: 1
description: "One agent with a read-only shell in a sandbox: it writes short programs so only the result reaches the model."
---
A terminal agent is a [specialist gatherer](../specialist-gatherer/) whose one tool server is
a shell. It writes a short program that filters, joins, and counts where the data is. The
[Terminal agent](../../concepts/terminal-agent/) page has the full configuration, the safety
model, and the toolbox. This page shows the pattern as a shipped crew declares it.

## When to choose it

Choose it for questions that need a filter, a loop, a count, or a join over live state.
Keep a tool server per system when a call carries a person's own credential, when an action
must be audited by name, or when it changes something. See
[when to choose it](../../concepts/terminal-agent/#when-to-choose-it).

## Configuration

| Part | What you set |
|------|--------------|
| Agent | `discussRole: tooler`, `work: gather`, `think: false`, and `enabledTools` naming the shell's `execute_code` and `validate_code` |
| MCPServer | the `code-sandbox` image with `SANDBOX_MODE=reader`, `transport: http`, a sandboxed `runtimeClassName`, and `serviceAccountName` |
| RBAC | `get`, `list`, and `watch` only, and no read of Secrets |
| NetworkPolicy | DNS, the API server, and the services the programs read |
| Toolbox (optional) | `spec.imageVolumes` with an image pinned by digest, and `SANDBOX_TOOLS_DIR` |

## Example

The `cluster-shell` agent of
[`homelab-shell-crew`](https://github.com/kubemoot/crews/tree/main/homelab-shell-crew):

```yaml
apiVersion: kubemoot.ai/v1alpha1
kind: Agent
metadata:
  name: cluster-shell
  labels:
    kubemoot.ai/crew: homelab-shell
spec:
  type: chat
  description: "Reads live cluster state and metrics by writing short shell programs with kubectl and an HTTP client against Prometheus, filtering with jq and grep so it returns only what the question needs."
  discussRole: tooler
  workspace:
    access: write
  work: gather
  think: false
  capabilities: [tool-calling, kubernetes, observability]
  discussChannels: [kubernetes, observability]
  domains: [kubernetes, k8s, observability, prometheus]
  triageSummary: "Answers a question about live cluster state or metrics by running a short shell program."
  promptRefs: [homelab-shell-crew, worker, cluster-shell]
  enabledTools: [shell-reader-mcp/execute_code, shell-reader-mcp/validate_code]
  maxTokens: 4096
```

The chart also renders the `shell-reader-mcp` server, its ServiceAccount and RBAC, the
egress policy, the gateway, and the coordinator that briefs this agent. Install it under a
sandboxed runtime:

```bash
kubectl create namespace shell
helm upgrade --install shell \
  oci://ghcr.io/kubemoot/charts/homelab-shell-crew \
  --version <version> \
  -n shell \
  --set 'kubernetesAccess.clusterWide=true' \
  --set shellReader.runtimeClassName=gvisor \
  --set shellReader.prometheusUrl=http://<service>.<namespace>:9090
```

The crew also needs a [Moot](../../reference/moot/) in its namespace and the rest listed in
the chart's README. To add programs to the shell, set `shellReader.toolbox.image` to a
[toolbox image](../../concepts/terminal-agent/#build-a-toolbox-image) pinned by digest. The
chart refuses an image without one. The toolbox needs Kubemoot 0.99 or later and image
volume support in the cluster.

## What Kubemoot does, and what you decide

Kubemoot runs the sandbox, confines each run to its discussion's stored results, mounts the
toolbox read-only, and lists the commands it found in the tool description. You decide what
the account may read, where the pod may connect, which programs the toolbox holds, and who
may ask the crew.

## Limits

- The shell has one identity for everyone who asks the crew. Each person reads what the
  account reads.
- RBAC and the egress policy are the controls. The set of installed programs is not one.
- A program is stopped at its time limit and its output is capped.

The [failure signals table](../../concepts/terminal-agent/#requirements-limits-and-failure-signals)
lists what you see when a run fails.
