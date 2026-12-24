---
title: "Agent patterns"
description: "The kinds of agent Kubemoot supports today, each with when to choose it, the configuration a crew designer writes, a working example, and its limits."
weight: 25
---
A pattern is a way to configure an [Agent](../reference/agent/) for one kind of job in a
crew. Each page gives when to choose the pattern, the fields it uses, an example, and its
limits. [Crews & Agents](../concepts/crews-and-agents/#agent-roles) has the overview of the
roles.

| Pattern | `discussRole` | Tools | Example |
|---------|---------------|-------|---------|
| [Terminal agent](terminal-agent/) | `tooler` | a read-only shell in a sandbox | `homelab-shell-crew` |
| [Coordinator](coordinator/) | `coordinator` | none | `homelab-shell-crew` |
| [Specialist gatherer](specialist-gatherer/) | `tooler` | part of one system's tools | `homelab-pilot-crew` |
| [Advisor](advisor/) | `analyst` | stored results, a few reads, or a sandbox | `oguide-crew`, `homelab-pilot-crew` |
| [Calculator](calculator/) | `analyst` | a compute sandbox | `homelab-pilot-crew` |
| [Researcher](researcher/) | `researcher` | web search and fetch | `homelab-pilot-crew` |
| [Help requester](help-requester/) | `tooler` | `request_help`, `ask_crew` | `chat-crew` |
| [Onboarding agent](onboarding-agent/) | unset | none | no shipped crew |

The example crews are charts in the [crews repository](https://github.com/kubemoot/crews).
The YAML on these pages is abridged from what those charts render. Helm labels, annotations,
keywords, comments, and replica and port settings are left out, and each page says where it
cuts more, such as a long `triageSummary`.

Every agent declares what it can do in `spec.capabilities` and never names a model. Kubemoot
[picks a model and an accelerator](../concepts/models-and-scheduling/) for each call.

{{< docs-index >}}

To have one crew call another, see [Crews as peers](../concepts/crews-as-peers/).
