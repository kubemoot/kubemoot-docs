---
title: "CrewForge"
linkTitle: "CrewForge"
weight: 40
description: "The VS Code extension for developing Kubemoot crews: create, edit, lint, deploy, ask, and test from the editor."
---

A **crew** is a team of AI agents that Kubemoot runs on your Kubernetes cluster, declared
as ordinary resources. A **Moot** is a shared home for crews: a project that owns its own
namespace. **CrewForge** is a VS Code extension for building and running crews without
leaving the editor. You scaffold a crew, edit it as code, deploy it to a Moot with
Helm, ask it questions, run its fitness scenarios, and see how the running crew differs
from your source.

It works through your kubeconfig, the same way [`kubectl kmoot`](../kmoot/) does, so no crew needs
a public address and no extra credential is involved (how the chat reaches a crew is in
[Settings and permissions](settings-and-permissions/#how-ask-reaches-the-crew)). CrewForge
writes only Kubemoot resources and Helm releases of them, and never touches a namespace: a
Moot owns its namespace, and the operator creates and removes it. The operator owns cleanup.

## A 60-second tour

![The Kubemoot view in VS Code's side bar. The Moots view lists the helpdesk crew with its agents and prompt modules; Crew Sources below it lists the helpdesk chart in the workspace, deployed in crew-helpdesk and in sync.](views.png)

1. Click the Kubemoot mark in the activity bar. **Moots** lists the Moots you may view,
   each by its own name, and expands to the crews in it. **Crew Sources** lists the crews
   in your workspace.
2. Click a crew, deployed or in your workspace, to open its dashboard: an overview, the
   source it renders, its live objects, and the diff between the two.
3. Choose **Ask** on a deployed crew to open a chat. Type a question and press Enter;
   each agent reports as it works, then the crew's answer follows.
4. Right-click a folder in the Explorer and choose **New Kubemoot Crew Here** to
   scaffold a crew, then **Deploy to a Moot...** to run it in a Moot you pick, or in a new
   one that **New Moot...** makes.

## Where to go next

{{< docs-index >}}

For the end-to-end workflow, start with
[Develop a crew in VS Code](develop-a-crew/). To install the extension, start with
[Install and connect](install-and-connect/).

## Status

CrewForge installs from the VS Code Marketplace and Open VSX, or offline from a `.vsix`;
see [Install and connect](install-and-connect/). It needs VS Code 1.95 or later.

## Related pages

- [kubectl kmoot](../kmoot/): the command-line counterpart, and the tool CrewForge calls to
  scaffold a crew.
- [Build a Crew](../../user-guides/build-a-crew/): the resource-level workflow the
  editor workflow wraps.
- [Define Fitness Functions](../../user-guides/define-fitness-functions/): write the
  scenarios Run Fitness executes.
- [Installation](../../introduction/installation/): install the operator CrewForge
  talks to.
