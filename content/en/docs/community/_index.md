---
title: Community
weight: 80
description: "Where to ask, contribute, and report. Contributing, governance, conduct, security, and releases in one place."
aliases:
  - /docs/contributing/
---

Kubemoot is an independent open-source project under the Apache 2.0 license. This
section is the one place that describes how the project works with the people around
it: how to reach us, how to contribute, who decides what, how conduct and security
reports are handled, and how releases are made. The `kubemoot` organization on GitHub
links here instead of repeating it.

## Where to go

| You want to | Go to |
|-------------|-------|
| Ask a question, share an idea, or show what you built | [GitHub Discussions](https://github.com/orgs/kubemoot/discussions) |
| Report a defect or request a feature on a specific repo | An issue on that repo, using its template |
| Reach us about anything else: questions, speaking, press, teaching, partnerships | [moot@kubemoot.org](mailto:moot@kubemoot.org) |
| Report a vulnerability (only) | [security@kubemoot.org](mailto:security@kubemoot.org), never a public issue. See [Security](security/) |
| Report a conduct concern | [conduct@kubemoot.org](mailto:conduct@kubemoot.org). See [Code of Conduct](code-of-conduct/) |
| See what changed in a release | The repository's GitHub Releases page. See [Releases](releases/#release-notes) |
| See where the project is headed | The [Roadmap](../introduction/roadmap/) |

The security address is only for vulnerability reports. Every other question goes to
[moot@kubemoot.org](mailto:moot@kubemoot.org) or GitHub Discussions.

Use Discussions when you are not sure whether something is a bug. A Discussion can
become an issue once it is clear what is broken; an issue opened too early usually
turns into a question.

Kubemoot has no commercial support. Support is community, best effort, from the
maintainer. If you are new here, run the [Quickstart](../introduction/install/)
on an empty `kind` cluster first; it exercises the same path CI checks on every release,
and a failure there is the fastest route to a useful report.

## In this section

{{< docs-index >}}

See [How Kubemoot Is Built and Secured](how-kubemoot-is-built-and-secured/) for how the
project's practices meet the OpenSSF Best Practices criteria.

## Organization and repositories

The [kubemoot organization](https://github.com/kubemoot) holds the operator
([kubemoot](https://github.com/kubemoot/kubemoot)), the packaged crews
([crews](https://github.com/kubemoot/crews)), the command-line tool
([kubectl kmoot](https://github.com/kubemoot/kmctl)), CrewForge for VS Code
([vscode-crewforge](https://github.com/kubemoot/vscode-crewforge)), and this site
([kubemoot-docs](https://github.com/kubemoot/kubemoot-docs)). The [Ecosystem](../ecosystem/)
chapter describes what each one is. Organizations and individuals using Kubemoot can
add themselves to the
[adopters list](https://github.com/kubemoot/kubemoot/blob/main/ADOPTERS.md).
