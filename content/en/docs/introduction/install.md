---
title: "Install with kubectl kmoot"
weight: 20
aliases:
  - /docs/introduction/quickstart/
description: "One command brings up Kubemoot on one machine: it finds your accelerator, suggests a model that fits, and ends with a crew that is ready to answer."
---

## What you need

Install three things yourself: Docker, kubectl and a model server. `kubectl kmoot install` downloads the Helm and kind it
runs itself (see [Helm and kind](../install-reference/#helm-and-kind)), so you do not install them.

- **Windows (PowerShell):** Docker Desktop (it brings kubectl) and [Ollama](https://ollama.com/download) (for a server on this machine, set `OLLAMA_HOST=0.0.0.0` as a user environment variable, then restart it). Open a new window afterwards.
- **macOS:** Docker Desktop, [Ollama](https://ollama.com/download), then `brew install kubectl`. Do not use `sudo`.
- **WSL or Linux:** Docker Engine, Ollama and `kubectl`. Do not use `sudo` for kubectl kmoot. This puts kubectl (amd64) in `~/.local/bin`:

```sh
mkdir -p ~/.local/bin
curl -fsSLo ~/.local/bin/kubectl "https://dl.k8s.io/release/$(curl -fsSL https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
chmod +x ~/.local/bin/kubectl
```

`~/.local/bin` must be on your `PATH`: add `export PATH="$HOME/.local/bin:$PATH"` to your shell profile and open a new
shell. For other processors see the [kubectl install page](https://kubernetes.io/docs/tasks/tools/). With snap,
`kubectl` needs `snap install --classic`.

The first install downloads the pinned Helm and kind (once) into your user cache directory and checks each
download against a checksum built into kmoot. A dry run (`--dry-run`) downloads nothing.

**Ollama.** Start it before you install (`ollama serve`, or the desktop app) so the install uses your machine's
accelerator. On Linux, install it with `curl -fsSL https://ollama.com/install.sh | sh`. With no Ollama server
answering, `--yes` picks the <a id="the-cpu-model"></a>CPU model: it runs in the cluster, downloads about 6 GB the first time and needs 10 GB of
free memory (see [The CPU model](../install-reference/#the-cpu-model)).

## Install

With [krew](https://krew.sigs.k8s.io/), the kubectl plugin manager (the plugin is listed in krew from the 0.99 release):

<!-- not-run: krew lists the plugin from the 0.99 release, and the install test uses the download script -->
```sh
kubectl krew install kmoot
```

Then run `kubectl kmoot install`.

Without krew, the download script installs the plugin from the release archive:

```sh
curl -fsSL https://kubemoot.org/get-kmoot | sh -
```

The download script picks your operating system and processor, downloads the `kubectl-kmoot` release, checks its checksum (and
its Sigstore signature when `cosign` is installed), and puts it under `~/.kmoot/bin`. In a terminal it then runs
`kubectl kmoot install`; otherwise it prints "Next: kubectl kmoot install". Flags after `sh -s --` go to `kubectl kmoot install`. Nothing is
installed outside `~/.kmoot`, no `sudo` is used, and no shell profile is edited. Add `~/.kmoot/bin` to your `PATH` so
kubectl finds the plugin later. Release archives (`kubectl-kmoot_<tag>_<os>_<arch>.tar.gz`, `.zip` on Windows) are also on the
[releases page](https://github.com/kubemoot/kmoot/releases).

If you shorten the command, one alias does it:

```text
alias km='kubectl kmoot'
```

Every answer has a flag, and a fully flagged run asks nothing:

```sh
curl -fsSL https://kubemoot.org/get-kmoot | sh -s -- --plain --yes --new-kind --model-server cpu
```

kubectl kmoot installs the operator, NATS (the moot's message bus) and a starter crew named `hello`, in a new kind cluster by
default. It shows a plan before it changes anything.

## What you will see

Example output; versions differ. The install ends with a trail of steps:

```text
  ┌  Kubemoot X.Y.Z into kind-kubemoot
  │
  ◇  Configuring qwen3:8b for Kubemoot (16k context)                      0:00
  ◇  Setting up the message bus                                           0:00
  ◇  Installing Kubemoot                                                  0:00
  ◇  Creating your first crew                                             0:00
  ◇  Checking that the crew is ready                                      0:00
  │
  └  Installed in 0:12
```

## If the install stops

A failed step prints the path of its log. Fix the cause, then resume with:

```sh
kubectl kmoot install --context kind-kubemoot --rerun
```

Images already downloaded are kept.

## Ask the crew a question

The install ends with a command like this. The first answer loads the model, so allow a minute or two:

```sh
kubectl kmoot --context kind-kubemoot conversation ask hello 'Why does chilling chocolate chip cookie dough overnight make better cookies?' -n hello
```

[After You Install](../next-steps/) walks through the dashboard, the model file and removing everything.

## Uninstall

<!-- not-run: the install test removes Kubemoot in its own step (with --yes and a clean-cluster check); this one asks first and deletes the test's cluster -->
```sh
kubectl kmoot uninstall --context kind-kubemoot
```

It shows what it will remove and asks first; without a terminal, pass `--yes`. For a kind cluster the install made, it
deletes the cluster.

## More detail

[Install Reference](../install-reference/) covers the checks and the plan, every question and flag, existing clusters,
model choice and memory sizing, the [CPU model](../install-reference/#the-cpu-model), release candidates and
[uninstall](../install-reference/#uninstall) in full.
