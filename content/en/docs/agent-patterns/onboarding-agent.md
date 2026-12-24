---
title: "Onboarding agent"
weight: 8
description: "An agent that reacts to a capability gap by proposing an MCP server, which you review and apply."
---
An **onboarding agent** listens for the coordinator's capability gap message and proposes an
MCP server that could fill it. When the person replies `onboard <domain>`, it posts a
proposed `MCPServer` manifest in the thread. It creates no resource.

## When to choose it

Choose it for a crew whose questions outgrow its tools and whose operator will review a
proposed manifest. The [Onboarding Guide](../../operating/onboarding-guide/) has the whole
flow and the parts that stay manual.

## Configuration

| Field | Value |
|-------|-------|
| `deployment.env` | `KUBEMOOT_ONBOARDING_MODE=true` |
| `discussChannels` | the channels the crew uses; with none, the agent does not listen |
| `discussRole` | unset |
| `capabilities` | what writing a proposal needs, such as `reasoning` |
| `promptRefs` | not needed: the operator adds its `kubemoot-onboarding` module |

## Example

No shipped crew includes this agent. A minimal declaration for a crew whose label is
`my-crew`:

```yaml
apiVersion: kubemoot.ai/v1alpha1
kind: Agent
metadata:
  name: onboarding
  labels:
    kubemoot.ai/crew: my-crew
spec:
  type: chat
  description: "Proposes an MCP server when the crew cannot answer a question."
  capabilities: [reasoning]
  discussChannels: [general]
  deployment:
    env:
      - name: KUBEMOOT_ONBOARDING_MODE
        value: "true"
```

## What Kubemoot does, and what you decide

The coordinator publishes the gap, and, when the crew has an onboarding agent, ends the
answer with the `onboard` reply hint. You review the proposal, apply the manifest, and create
the Tooler that uses the new tools.

## Limits and failure signals

- A proposal comes from what the model knows, with no registry search. Check that the image
  exists and that you trust it.
- The agent's acknowledgement says it is setting up a Tooler. Nothing is created until you
  apply a manifest.
- It skips a gap where the agents reached their tools and got no usable answer. A gap caused
  by a failing tool or backend still draws a proposal, so check the failing server first.
- With `discussRole` unset, the agent is also a general member the coordinator can select.
