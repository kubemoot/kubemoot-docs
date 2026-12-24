---
title: "Help requester"
weight: 7
description: "A Tooler that asks the Moot for help from outside the crew: a seat at the table or an independent sub-crew."
---
A **help requester** is a Tooler with two tools, `request_help` and `ask_crew`. When the crew
lacks the knowledge or skill a question needs, it asks for a seat (a copy of a template agent
that joins the table) or an independent sub-crew, and reports what came back.

## When to choose it

Choose it when some questions need a skill the crew should not carry all the time, and your
[Moot](../../reference/moot/) offers that skill as a template agent or a crew definition.
When the other crew already stands and you know which one to ask, see
[Crews as peers](../../concepts/crews-as-peers/).

## Configuration

| Part | What you set |
|------|--------------|
| Agent | `discussRole: tooler`, `work: gather`, `enabledTools: [request_help, ask_crew]` |
| MCPServer | the crew liaison as an `externalEndpoint`, with a projected token |
| MCPGateway | a gateway that selects that server |
| Moot | in the crew's namespace: peer calls allowed, `crews.formation.enabled`, and a [pool](../../reference/moot/#pool-limits-and-the-budget) of template agents, or of crew definitions, each definition with a fitness baseline |

## Example

[`chat-crew`](https://github.com/kubemoot/crews/tree/main/chat-crew) adds the specialist when
you set the chart value `recruitment.enabled` to `true`. Abridged, with the model timeout
variable left out:

```yaml
apiVersion: kubemoot.ai/v1alpha1
kind: Agent
metadata:
  name: help-requester
  labels:
    kubemoot.ai/crew: chat
spec:
  type: chat
  description: "Help requester: brings in help from outside the crew when the table lacks what a question needs, asks the sub-crew that comes, and reports what came back or that help was refused"
  discussRole: tooler
  work: gather
  capabilities: [tool-calling]
  discussChannels: [general]
  domains: [outside help]
  triageSummary: "Brings in a seat or an independent sub-crew when the crew lacks the knowledge or skill a question needs, asks it, and reports what came back."
  promptRefs: [chat-crew, help-requester]
  enabledTools: [request_help, ask_crew]
  temperature: "0.3"
  maxTokens: 1024
```

The chart renders the liaison `MCPServer` and the gateway with it. The chart value
`recruitment.liaisonEndpoint` is the address of the liaison in your cluster.

## What Kubemoot does, and what you decide

Kubemoot records each request as a [Recruitment](../../reference/recruitment/), checks it
against the Moot's limits, seats or forms the help, and retires it when the conversation
ends. The agent's model decides whether to ask and writes the brief. You decide what the pool
offers, the limits, and who approves.

## Limits and failure signals

- Formation is off in a Moot until you turn it on, and a request is then refused with a
  reason.
- Approval defaults to `asker`, so the request waits in `NeedsApproval` until that person
  decides.
- A thread that settles before the help is ready ends the request.
- On refusal or failure the crew answers with what it has.
- Recruitment is a `v1alpha1` API, and its fields can change.
