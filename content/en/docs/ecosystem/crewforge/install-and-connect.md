---
title: "Install and connect"
weight: 10
description: "Install the CrewForge extension, point it at a cluster, and what it shows when the cluster cannot be reached."
---

CrewForge installs from the VS Code Marketplace and connects through the kubeconfig you already
use. This page covers the prerequisites, the install, how CrewForge chooses a cluster,
and what it tells you when it cannot reach one.

## The short path

1. **No cluster with Kubemoot yet?** Run [`kubectl kmoot install`](../../../introduction/install/).
   It sets up Kubemoot on a local kind cluster, or on one of your kubectl contexts.
2. **Install the extension** (below), then open the Kubemoot view. CrewForge connects through
   your kubeconfig, with no sign-in of its own.
3. **Check the status bar.** It names the context CrewForge uses; click it to switch.
4. **On a cluster with no crews**, **Moots** lists the Moots you may view and **Crew Sources**
   is empty. Scaffold a crew with **New Kubemoot Crew Here**, or see
   [Troubleshooting](../troubleshooting/#moots-is-empty) if you expected to see crews.

Browsing crews and chatting need only a kubeconfig. Developing a crew needs the tools below.

## Prerequisites

| You need | For |
|---|---|
| VS Code 1.95 or later | Running the extension. |
| A kubeconfig with access to a cluster that runs the [Kubemoot operator](../../../introduction/installation/) | Everything. CrewForge lists the crews your account can read. |
| `kubectl` on your PATH | Deploying a bundle of plain manifests (`kubectl apply --server-side`). |
| `helm` on your PATH | Deploying a crew chart, and Lint. Without it, Lint says where to get it. |
| `kubectl kmoot` on your PATH (a current release) | Creating crews. See below. |
| `git` on your PATH (optional) | Recording the revision a crew was deployed from, and deploying an earlier commit. |

Browsing crews and chatting need only the kubeconfig. Developing a crew needs the rest.

**kubectl kmoot.** Install a [current `kubectl kmoot`](../../../user-guides/kmoot/#install) (its `kubectl kmoot create` takes `--display-name`). It is needed for **New Kubemoot Crew Here** and **Add Crew...**, which run `kubectl kmoot crew init` (or `kubectl kmoot create --chart`) to scaffold the starter crew. CrewForge checks kubectl kmoot before it asks you anything. When kubectl kmoot is missing or too old, the message names the path searched, the version found and the version needed, and offers **Open Releases**. CrewForge scaffolds with `kubectl kmoot crew init` when your kubectl kmoot has it, and with `kubectl kmoot create` on an older release.

Your account's cluster permissions are listed in
[Settings and permissions](../settings-and-permissions/#what-your-account-needs).

## Install

CrewForge is a Preview extension (0.x): its features and settings may change between
releases.

1. **VS Code Marketplace.** Open the Extensions view, search for "CrewForge" (publisher
   Kubemoot), and choose Install. Or from a terminal:
   `code --install-extension kubemoot.crewforge`. The listing is on the
   [Marketplace](https://marketplace.visualstudio.com/items?itemName=kubemoot.crewforge).
2. **Open VSX**, for VSCodium, Cursor, Gitpod, and other editors that use it: install
   [kubemoot.crewforge](https://open-vsx.org/extension/kubemoot/crewforge) from the
   editor's Extensions view.
3. **Offline.** Download `crewforge-<version>.vsix` from the extension's
   [GitHub releases](https://github.com/kubemoot/vscode-crewforge/releases), then either
   run **Extensions: Install from VSIX...** from the Command Palette and choose the file,
   or run `code --install-extension crewforge-<version>.vsix` in a terminal.

The Kubemoot mark (the round table) appears in the activity bar.

CrewForge runs where your folder is open. In a WSL or other remote window, install it
into the remote: search the Extensions view while connected to the remote, run
**Extensions: Install from VSIX...** there, or run `code --install-extension` from a
terminal inside it. The extension then reads the
kubeconfig, and runs `helm`, `kubectl`, and `kubectl kmoot`, on the remote machine, so those
tools and the kubeconfig must be there.

## Connect to a cluster

CrewForge reads the kubeconfig from, in order:

1. the `crewforge.kubeconfig` setting;
2. every file in the `KUBECONFIG` environment variable, merged the way `kubectl` merges
   them;
3. `~/.kube/config`.

It uses the kubeconfig's current context unless the `crewforge.context` setting names
another.

- **CrewForge: Select Kubeconfig File** points CrewForge at a different file. Its dialog
  opens in the folder of the first file in `KUBECONFIG`, else in `~/.kube`.
- **CrewForge: Select Kubernetes Context** (the server icon on the Moots view,
  or the connection item in the status bar) switches cluster.

VS Code started from the Dock or the Start menu does not see a `KUBECONFIG` exported in a
terminal. Point CrewForge at the file with **Select Kubeconfig File**, or start VS Code from
the terminal. If the path is a folder, or no file is there, CrewForge says so in plain words
and names the command.

By default CrewForge reads the namespace your kubeconfig context sets, and every
namespace when the context sets none or that namespace holds no crews. To choose the
namespaces yourself, set `crewforge.namespaces` to a list, or to `*` for every namespace.
See [Settings and permissions](../settings-and-permissions/).

### What you are connected to

The status bar always shows the context CrewForge uses, with the kubeconfig file's name
when it is not the default.

![The status bar of a VS Code window: the crew of the open file, "helpdesk: deployed in crew-helpdesk, changed", and the connection, "kind-dev (config)".](../status-bar.png)

Click the connection item to switch context. Its tooltip, the first item of Deployed
Crews, the Crews Overview header, and **CrewForge: Show Connection Info** all give
CrewForge's version, the Kubemoot operator's version, the Kubernetes server version, and
the context and server address. **Show Connection Info** has a Copy button for bug
reports.

## When the cluster cannot be reached

CrewForge says what went wrong in plain words, with the context and the server it
tried. The trees, the status bar, the dashboards, Show Connection Info, and error
notifications all offer **Select Kubernetes Context**. The raw error stays in the
tooltip or under Details.

![The Moots view showing "No response from context kind-staging at http://127.0.0.1:1." with a Select Kubernetes Context item below it.](../unreachable.png)

| CrewForge says | What it means |
|---|---|
| No response from context X at URL. Is the cluster running? | The connection was refused. The cluster, or the port-forward in front of it, is not running. |
| No answer in time from context X at URL. Is the cluster running, and can this computer reach it (network, VPN)? | The request timed out. Check the network or VPN. |
| Cannot find the server of context X: its host name does not resolve. | DNS cannot resolve the server address in the kubeconfig. |
| The connection to context X was cut. The API server may be restarting. | The connection reset. Try again in a moment. |
| The server of context X presented a certificate this kubeconfig does not trust. | The kubeconfig may be for another cluster, or its CA data is out of date. |
| Context X did not accept your credentials. | The token expired. Get a fresh kubeconfig or log in again. |
| Your account in context X is not allowed to do this. | The cluster refused the request; its answer names what was denied. |
| CrewForge could not get credentials for context X from the kubeconfig. | A login plugin (`gcloud`, `aws`, `kubelogin`) failed or is missing. |

A request that gets no answer from the API server for 20 seconds fails with one of these
messages instead of waiting on the operating system. Chat streams are not limited that
way.

If a crew list is empty and no message appears, the context is reachable but shows no
crews. The view offers **Select kubeconfig** and **Select context**. Also check
`crewforge.namespaces`, the namespace of your kubeconfig context, and your account's
permissions.

## Next

- [Develop a crew in VS Code](../develop-a-crew/): create, deploy, and test your first
  crew.
- [Troubleshooting](../troubleshooting/): a page that stays on "Reading...", a missing
  tool, a schema mismatch, and where the logs are.
