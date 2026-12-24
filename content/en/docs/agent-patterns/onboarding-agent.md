---
title: "Onboarding agent"
weight: 8
description: "An agent that only proposes: it reacts to a capability gap with an MCP server you review and apply."
---
An **onboarding agent** only proposes. It creates nothing and searches no documentation.
When the coordinator reports a capability gap, the agent posts a suggested MCP server in the
thread, after the answer. When the person replies `onboard <domain>`, it posts an
`MCPServer` manifest, which may name a different server from the one it suggested first.

## When to choose it

Choose it for a crew whose questions outgrow its tools and whose operator will check a
proposal before applying it. The [Onboarding Guide](../../operating/onboarding-guide/) has
the flow, the consent forms, and the manual steps.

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

Kubemoot reports the gap and gives the agent its instructions. You decide whether to apply
the manifest, and you create the Tooler that uses the new tools.

## Limits and failure signals

- The agent's reply to `onboard` says it is setting up a Tooler and looking for
  documentation. Neither happens.
- A proposal is model text. Check that the image exists and that you trust it.
- A gap caused by a failing tool or backend also draws a proposal, so check the failing
  server first.
- With `discussRole` unset, the agent is also a general member the coordinator can select.
