---
title: "Install with kmctl"
weight: 20
aliases:
  - /docs/introduction/quickstart/
description: "One command brings up Kubemoot on one machine: it finds your accelerator, suggests a model that fits, and ends with a crew that is ready to answer."
---

## The short version

Install these first, then run one command.

- **Windows (PowerShell):** Docker Desktop, [Ollama](https://ollama.com/download) (for a server on this machine, set `OLLAMA_HOST=0.0.0.0` as a user environment variable, then restart it), and `winget install Helm.Helm Kubernetes.kind`. Open a new window afterwards.
- **WSL or Linux:** Docker Engine, Ollama, `helm`, `kind` and `kubectl`. Do not use `sudo` for kmctl. The [Linux tools](#linux-tools-without-sudo) section has the commands.
- **macOS:** Docker Desktop, [Ollama](https://ollama.com/download), then `brew install helm kind kubectl`. Do not use `sudo`.

```sh
curl -fsSL https://kubemoot.org/get-kmctl | sh -
```

The download script picks your operating system and processor, downloads the `kmctl` release, checks its checksum (and
its Sigstore signature when `cosign` is installed), and puts it under `~/.kmctl/bin`. In a terminal it then runs
`kmctl install`; otherwise it prints "Next: kmctl install". Flags after `sh -s --` go to `kmctl install`. Nothing is
installed outside `~/.kmctl`, no `sudo` is used, and no shell profile is edited. Add `~/.kmctl/bin` to your `PATH` to
run `kmctl` again later.

Every answer has a flag, and a fully flagged run asks nothing:

```sh
curl -fsSL https://kubemoot.org/get-kmctl | sh -s -- --plain --yes --new-kind --model-server cpu
```

**Ollama.** Start Ollama before you install (`ollama serve`, or the desktop app) so the install uses your machine's
accelerator. On Linux, install it with `curl -fsSL https://ollama.com/install.sh | sh`; for Windows and macOS use the
[download page](https://ollama.com/download). With no Ollama server answering, `--yes` picks the CPU model: it runs in
the cluster, downloads about 6 GB the first time and needs 10 GB of free memory (see [The CPU model](#the-cpu-model)).
kmctl shows the download as it goes. When the install ends, [When it finishes](#when-it-finishes) shows what you get
and the command to ask the crew a question. The sections below hold the detail.

`kmctl install` installs Kubemoot on one machine from the published charts: the operator, NATS
(the moot's message bus, always installed) and a starter crew named `hello`. It needs `kubectl` and
`helm`, and `docker` and `kind` for a new kind cluster. It runs on Linux, macOS and Windows (PowerShell; WSL works too).

### If the install stops

A failed step prints the path of its log. Fix the cause, then resume with:

```sh
kmctl install --context kind-kubemoot --rerun
```

Images already downloaded are kept.

## Before you start

`kmctl install` needs no administrator rights on any platform, and it lists anything missing in one message (a dry run
shows the plan and a "Missing tools:" field, then "Install these, then run: ..."). The tools it needs are `kubectl` and
`helm`, plus `docker` and `kind` for a new kind cluster. Kubemoot's images are built for amd64 only: an arm64 cluster is
refused ("arm64: not supported yet" in the menu), a Mac with Apple silicon warns that Docker Desktop runs them under
emulation (turn on Rosetta in Docker Desktop, Settings, General), and a cluster with both kinds of nodes warns that the
agents need the amd64 nodes.

**Windows.** Run kmctl from a normal PowerShell or Command Prompt (`cmd.exe`), not "Run as administrator". Every command below
is the same in both; in `cmd.exe` run kmctl as `%USERPROFILE%\kmctl\kmctl.exe install` (or put its folder on PATH). A console
that cannot draw menus (an old console host without virtual terminal support) gets the plain prompts, and kmctl says so;
Windows Terminal and current PowerShell windows draw the menus. kmctl keeps its files under
`%USERPROFILE%\.config\kubemoot` (the model file and the install records), reads your kubeconfig from `KUBECONFIG` or
`%USERPROFILE%\.kube\config`, and reads the free memory with the Windows API. Ctrl-C at a question exits with code 130 there too.

1. Install Docker Desktop. Its own Kubernetes may stay off when kind makes the cluster; kubectl comes with it.
2. Install Ollama for Windows, then set `OLLAMA_HOST=0.0.0.0` as a user environment variable and restart Ollama, so the
   cluster can reach it (see [How the cluster reaches Ollama](#how-the-cluster-reaches-ollama)).
3. Install the two tools, then open a new PowerShell or `cmd.exe` window so PATH is updated:

   ```powershell
   winget install Helm.Helm
   winget install Kubernetes.kind
   ```

4. Check each tool: `helm version`, `kind version`, `docker version`, `ollama --version`.

**macOS.** Install Docker Desktop and Ollama, then `brew install helm kind kubectl`. Do not use `sudo`: the install
writes to your own kubeconfig and `~/.config/kubemoot`, and an elevated run would write them for the wrong user.
Check with the same four commands.

**Linux.** Install Docker Engine and Ollama, then the three tools below. Do not use `sudo` for `kmctl install` itself.
Check with the same four commands.

### Linux tools without sudo

These commands put `kind`, `kubectl` and `helm` (for amd64) in `~/.local/bin`:

```sh
mkdir -p ~/.local/bin
curl -fsSLo ~/.local/bin/kind https://github.com/kubernetes-sigs/kind/releases/latest/download/kind-linux-amd64
curl -fsSLo ~/.local/bin/kubectl "https://dl.k8s.io/release/$(curl -fsSL https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
chmod +x ~/.local/bin/kind ~/.local/bin/kubectl
curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | USE_SUDO=false HELM_INSTALL_DIR=~/.local/bin bash
```

`~/.local/bin` must be on your `PATH`; add `export PATH="$HOME/.local/bin:$PATH"` to your shell profile and open a new
shell. For other processors see the install pages of [kind](https://kind.sigs.k8s.io/docs/user/quick-start/#installation),
[kubectl](https://kubernetes.io/docs/tasks/tools/) and [helm](https://helm.sh/docs/intro/install/). If you use snap,
`kubectl` and `helm` need `snap install --classic`.

The cluster needs **Kubernetes 1.35 or later**, with containerd 2.1 or CRI-O 1.31 or later, because the vector store
mounts its pgvector extension as an image volume (the current `kind` node image qualifies), a default StorageClass, and
permission to create CRDs and namespaces. The install stops before it changes anything, naming what is missing, when the
context is unreachable, when Kubemoot is already installed there, or when the cluster lacks one of these. A node needs 2
CPUs and 10 GB free for the CPU trial (3 GB when Ollama or vLLM already runs on your machine); the install reads the free
memory first and stops, saying how much is free and what to do, when it is below that.

## What it installs

| Step | What | Why |
|---|---|---|
| 1 | NATS with JetStream | Every discussion is carried over NATS; the operator bootstraps its streams. |
| 2 | Ollama on CPU (only when no model server is chosen on your machine), and the CloudNativePG operator | Ollama is the CPU trial's model server: familiar, and it runs anywhere. Its models live on a 10 Gi PersistentVolumeClaim, so a restart of the pod, the operator or the node does not download them again; uninstalling deletes the volume. `kmctl install --rerun` over a trial installed before this volume existed replaces the Ollama Deployment and downloads the models once more, onto the new volume. CloudNativePG runs the vector store (PostgreSQL with pgvector) the operator chart creates in step 3; a crew that uses RAG needs one. |
| 3 | The operator Helm chart, minimal profile, which always runs the placement service, with the dashboard on, a `ModelServer` for the model server, and the chosen model in the cluster's model catalog | The dashboard has no login, so it gets no route; `kmctl install` prints the `kubectl port-forward` command that opens it. Admission webhooks, Grafana dashboards, the internal MCP servers, the NATS MCP server, and the verify runner are off. The `ModelServer` is the endpoint the scheduler binds agents to at inference time. |
| 4 | The operator marks the `ModelServer` ready and downloads the model onto it | The model is a catalog entry, not part of the crew: `kmctl install` waits for the download to finish. |
| 5 | The `hello` crew: a coordinator plus one Tooler, with no Models of its own | The smallest crew that actually deliberates; its prompts are ADL rules you can `kubectl apply` and change. |
| 6 | Optional with `--ask`: one question through the crew's discussion gateway | The answer comes back as the discussion's synthesis. CI asks one on every release and also reads the server each model call was placed on and why; it fails when a call has no server or its pick reason says "static". |

Every wait polls a Kubernetes status field rather than sleeping a fixed time, so each step finishes as soon as the
cluster is ready. The installer's manifests are the `quickstart/` directory of the Kubemoot repository; a release
attaches them as `installer-manifests.tar.gz` with signed checksums, and `--manifests DIR` uses a checkout's copy.

## What it asks

1. **Where to install.** A new kind cluster named kubemoot (the default), or one of your kubectl contexts
   (the menu marks yours "your current kubectl context"). Every install can be removed with
   `kmctl uninstall --context NAME`: it removes what the install added, and for a new kind cluster it
   deletes the cluster. A context that already has Kubemoot is listed with its version when kmctl can read
   it ("already has Kubemoot X.Y.Z; kmctl does not install over it"), read from the `kubemoot-operator`
   Helm release, else from the operator Deployment's image tag. Picking it gets the refusal. A context that
   does not answer says why (a timeout reads "did not answer in 3 s"): Docker Desktop's context asks you to start Docker Desktop and turn on its
   Kubernetes (Settings, Kubernetes), a `kind-*` context asks you to start Docker (Docker Desktop, or the
   Docker engine in WSL). A new kind cluster also needs Docker running, and the install stops with that
   message before it changes anything.
2. **Which model server.** Where the crew's models run, named by the server and where it runs: "Ollama 0.9.1
   on this machine (http://localhost:11434)" (the version is read from the server and left out when it does not say), or "A small model on the CPU in the cluster (answers will be
   slow)". The menu says "Next you choose the model it runs." The menu always ends with "A model server at another
   address", which takes any URL, host name or IP address, with an optional port (a name with no port is taken as
   Ollama's, 11434). It checks that the server answers as Ollama or as an OpenAI-compatible server, and when it does
   not, it says why and asks again or goes back to the menu. When no server was found, the menu says so and names
   this option for a server on another machine, such as Ollama on a gaming PC while kmctl runs on a laptop.
3. **Which model.** With Ollama, the question "Which model should the crew use?".

In the menus, Esc goes back to the previous question with your last answer preselected, and what follows it is
read again (a changed target is checked again, a changed server's models are read again). Esc on the first question
does nothing, and Esc while a list is filtering clears the filter first. Ctrl-C quits. With `--plain`, type `b` at a
prompt to go back. `--yes` asks nothing.

With `--plain` the same wording prints as a line above each question. More model servers can be added to
the model file later, and Kubemoot picks one per call.

A question that a flag or `--yes` answers draws no menu. The install shows that answer as a row under "Your choices"
and, in the plan, names the flag that set it, for example `Model  qwen3:8b, 16k context (set by --model)`. Ctrl-C at a
question prints "Cancelled. Nothing was changed." and exits 130. `--version` and `--manifests` exclude each other (a
release candidate takes both, with `--source`), and manifests of an older release are refused with the version found.

## What the install shows

Every run uses one layout, from the first check to the last command. Version numbers in the sample screens are placeholders (`X.Y.Z`); yours show the real ones. Each section opens with a rule:

1. **Kubemoot Installer** is the title rule, with the kmctl version at its right.
2. **Checking this machine** is a trail of checks: the installer files (downloaded and verified), your clusters, the
   accelerator and the model server with the models it holds.
3. **Your choices** holds the questions, or one row for each answer a flag gave.
4. **What the install will do** is the plan, in plain words, before anything changes.
5. **Installing** is a trail of numbered steps, each with its time.
6. **Kubemoot VERSION is installed** and **Next steps** close the run.

The checks come first, so a missing tool or an unreachable cluster stops the install before it asks anything:

```text
── Checking this machine ──────────────────────────────────────────────────────

  ┌  Installing Kubemoot X.Y.Z
  │
  ◇  Installer files: downloaded and verified
  ◇  Clusters: 2 in your kubeconfig
  ◇  Accelerator: NVIDIA GeForce RTX 5070 Laptop GPU, 8 GB
  ◇  Model server: Ollama at http://localhost:11434
  │  models: qwen3:8b, nomic-embed-text:latest
  │
  └  Ready to plan
```

### The plan

The plan shows where Kubemoot goes, the Kubernetes version (a new kind cluster shows the kind node image), the
accelerator, the model server, the model with its memory and download size, the embedding model, the memory needed
against the memory free ("needs 3.0 GiB; 20.1 GiB free", or "needs 3.0 GiB; Docker may use 2.0 GiB" when Docker's
limit is the smaller), where the model file goes, and what is and is not installed:

```text
── What the install will do ───────────────────────────────────────────────────

  Where           a new kind cluster named kubemoot (context kind-kubemoot)
                  (set by --new-kind)
  Kubernetes      vX.Y.Z (kind X.Y.Z, kindest/node:vX.Y.Z)
  Accelerator     NVIDIA GeForce RTX 5070 Laptop GPU, 8 GB
  Model server    Ollama on this machine (http://localhost:11434) (set by
                  --model-server)
  Model           qwen3:8b, 16k context, no download; the crew uses
                  qwen3:8b-kubemoot (set by --model)
  Embeddings      nomic-embed-text (already in Ollama)
  Cluster memory  needs 3.0 GiB; 16.0 GiB free (Docker did not say how much it
                  may use)
  Model file      CONFIG_DIR/model.yaml (new)
  Installs        Kubemoot X.Y.Z, NATS (the message bus), and the crew hello
                  with its Moot (set by --version)
  Left out        Observability (Grafana, Prometheus, Tempo); see
                  https://kubemoot.org/docs/introduction/install/#add-observability
```

Rows appear only when they apply:

- **Downloads** lists what comes over the network, with the total: "about 5.8 GB (the
  model server 3.47 GB, the model about 2.1 GB, embeddings 274 MB); expect a few minutes on a fast connection".
- **Registry** names the registry of `--source` and the file that holds its credentials. The credentials are never shown.
- **Not verified** lists each opt-in that turns a check off (`--source`, `--manifests`, `--allow-unsigned`,
  `--insecure-registry`), in one line each.
- **Architecture**, **Missing tools** and **Warning** name what is unusual about this machine or target.

`--dry-run` stops after the plan and prints what it would create, so you can read it first. The memory line says
which memory limits the install: the nodes' allocatable memory for an existing context, and for a new kind cluster
the machine's free memory against what Docker may use.

### The installing trail

Each step shows when it starts and when it ends, with its time. The running step shows a spinner and, under it, a
live line in plain words about what the cluster is doing now, such as the image being downloaded or the pod that
is not yet ready. A step that waits stops early when an image cannot be pulled, and says which one.

```text
Installing ─────────────────────────────────────────────────────────────────

  ┌  Kubemoot X.Y.Z into kind-kubemoot
  │
  ◇  Configuring qwen3:8b for Kubemoot (16k context)                      0:00
  ◇  Preparing the cluster                                                0:00
  ◇  Setting up the message bus                                           0:00
  ◇  Installing the document store                                        0:00
  ◇  Installing Kubemoot                                                  0:00
  ◇  Starting the document store and connecting the model server          0:00
  ◇  Creating your first crew                                             0:00
  ◇  Checking that the crew is ready                                      0:00
  │
  └  Installed in 0:12
```

The steps change with your choices: a model that Ollama lacks adds a download step first, and the CPU path adds
"Downloading the model server" (see [The CPU model](#the-cpu-model)). A failed step turns red (`▲`) and names the
cause and what to do. Under "Details for a bug report" it shows the last lines of the failed command's output, and
it ends with the path of a log file that holds the full command and output (`kmctl-DATE-TIME.log` under `logs` in
kmctl's config directory):

```text
  ▲  Setting up the message bus                                           0:00
  │  Error: INSTALLATION FAILED: the server could not find the requested
  │  resource
  │
  └  Install stopped at step 3 of 8 (Setting up the message bus)
```

Attach that log to a [bug report](https://github.com/kubemoot/kubemoot/issues). Fix the cause and run `kmctl install` again. An install that stopped halfway is
recorded, so `kmctl uninstall` removes what it made.

## The accelerator

The install looks for an accelerator on the machine and says what it found, for example "NVIDIA
GeForce RTX 5070 Laptop GPU, 8 GB (7.0 GB free)", or "none: models run on the CPU".

- **NVIDIA:** it reads `nvidia-smi`. On WSL it also tries `/usr/lib/wsl/lib/nvidia-smi`, where the tool is
  often not on the `PATH`; on Windows it tries `nvidia-smi.exe`. With several GPUs it lists them all and
  uses the one with the most memory.
- **Apple Silicon:** the memory is unified, so about 70% of the RAM counts as usable, and the install says so.
- **None found:** models run on the CPU.

A tool that is missing, fails or prints something unreadable means "none found". The install goes on.
`--accelerator-memory GiB` sets the memory by hand; `0` means CPU only.

## Which model

The question opens with one line naming the accelerator ("Accelerator: NVIDIA GeForce RTX 5070 Laptop GPU, 8 GB (7.0 GB free)",
or "No accelerator: models run on the CPU"), then the suggestion. It lists the largest model that fits first, marked recommended, then the others that fit, then
the ones that need more memory ("needs about 24.8 GB at a 16k context", the smallest first), and last "Other: type a model name".

The suggested models, and whether each was tested with Kubemoot ("tested with Kubemoot" or "not yet tested with
Kubemoot"), come with the Kubemoot release: kmctl reads them from `models.yaml` in the release's verified installer
manifests, so a new kmctl is not needed when testing changes. A manifests directory without `models.yaml` is refused.
Where to change the model afterwards is in [The model file](#the-model-file).

Each entry shows the memory the model would use, estimated as the download size, plus the context's cache scaled
to the window, plus a fixed overhead for the model server; the figures are in `models.yaml`. The install picks the
window per model: 32k if the estimate at 32k fits the accelerator's total memory, else 16k, and with no accelerator
8k. A model that does not fit even at 16k says "needs about X GB at a 16k context", and the
recommended one is the largest that fits. The menu names the window ("uses about 12.5 GB with a 16k context"), and the
configured model Ollama serves and the model file use that same window. A model you type, which has no figures, gets a
window by the accelerator's memory (16k under 12 GiB, 32k from 12 GiB, 8k with none).

You can always choose a model that does not fit, from the menu or by typing a name (`--model` too). The install asks
nothing more: it prints one warning that Ollama will run part of the model on the CPU, which is slower (`ollama ps`
shows the split), and goes on, with a 16k context for a listed model. `--yes` only ever takes the recommended model.
If detection reads your card's memory wrong, for example a modded card with more memory than it was sold with, declare
the real memory with `--accelerator-memory GiB`.
When NVIDIA's tool reports the free memory, the accelerator line shows it ("with 8 GB (7.4 GB free)"), and a
model that fits the total but not the free memory is marked "more than is free now". After the first
answer, `ollama ps` shows whether the model runs fully on the GPU ("100% GPU") or partly on the CPU, which is slower.

| Accelerator memory | Model (Ollama tag) | Hugging Face repository (vLLM) |
|---|---|---|
| 24 GiB or more | `qwen3:32b` | `Qwen/Qwen3-32B-AWQ` |
| 12 GiB or more | `qwen3:14b` | `Qwen/Qwen3-14B-AWQ` |
| 6 GiB or more | `qwen3:8b` | `Qwen/Qwen3-8B-AWQ` |
| CPU only | `granite4.1:3b` | |

This is a suggestion, not a limit. Any name you type is accepted if it is a valid Ollama name (no spaces); one outside
the list is flagged as not tested with Kubemoot. Picking a model that will not fit asks "Download anyway?" (the default
is No, and the list comes back). `--model NAME` answers the question up front and is allowed to name a model that will
not fit, with the same warning; `--yes` takes the recommended model and draws no menu (`--plain` asks the question as a
plain line prompt that shows the default, `Enter a number between 1 and 5 [1]:`). Models already on your Ollama appear too, except embedding
models, with those that can call tools first.

When Ollama lacks the model, the install downloads it first, shows the progress, and states the download
size before it starts. If the download fails, the install stops before it changes the cluster and says
how to retry (`ollama pull NAME`, then `kmctl install` again). `--download-timeout` sets how long it may take.

With no model server found, the install says so and offers three choices: stop, so you can install Ollama from
<https://ollama.com/download> and run `kmctl install` again, run the small CPU model in the cluster (slow, and the
accelerator is not used), or give the address of a model server on another machine.

## How kmctl finds the model server

kmctl looks at these addresses, in this order, and lists each server it finds once, with its models:

1. `--model-endpoint URL`, when given. It is the only address looked at, and it can name any host, not only this machine.
2. The address the `OLLAMA_HOST` environment variable names, read the way Ollama reads it. A value with no scheme is
   `http`, and with no port it is port 11434. An `http://` or `https://` URL with no port uses 80 or 443. A host of
   `0.0.0.0`, or an empty host, means this machine.
3. This machine, on port 11434 (Ollama) and port 8000 (an OpenAI-compatible server such as vLLM).

With `--yes` nothing is asked: `OLLAMA_HOST` is honored, and with no server found the CPU model is used. With
`--model-server host` and no server found, the install stops and names `--model-endpoint`.

## Why the model is configured

Kubemoot reaches Ollama through its OpenAI-compatible API, which cannot set the context window, so Ollama
would serve its short default. After the download, the install asks Ollama to configure the model: a named
variant, `<tag>-kubemoot`, that holds the window (`num_ctx`): 8192 tokens with no accelerator, 16384 tokens under
12 GiB of accelerator memory, 32768 from 12 GiB. This adds no weights and downloads nothing; the weights load into
accelerator memory on the crew's first call. The crew uses the variant, and its Model declares the same
`contextLength`. A variant that already has the same window is reused, and one with another window is reconfigured (the plan says so); if it cannot be configured, the
install stops before it changes the cluster. To change the window, configure it again with another
`num_ctx` (the model file shows the command) and edit `contextLength` to match. `kmctl uninstall` removes
the configured variant only when the install made it, and never the base model.

`model.yaml` also holds a Model for the base model with `disabled: true`. Ollama reports the base model too, and
Kubemoot's catalog would offer it at the short window Ollama serves it at, so the crew uses only the copy with the
larger context window.

## The model file

The model server and the model are written to `model.yaml` in kmctl's config directory
(`~/.config/kubemoot/model.yaml`, or under `$XDG_CONFIG_HOME`) and applied from it. The file starts with a
comment that says what to edit and how to apply it. More model servers can be added there, and Kubemoot picks
one per call. To change the model later:

```sh
ollama pull NEW_TAG                      # on the machine that runs Ollama, when the tag changes
# edit spec.model of the Model in the file, then:
kubectl --context CONTEXT apply -f ~/.config/kubemoot/model.yaml
```

A file from an earlier install is shown (the summary names its model) before it is replaced.

## How the cluster reaches Ollama

The cluster must reach the model server, and for a server on this machine the install picks the address by the target, before it
writes `model.yaml`. The plan (and `--dry-run`) prints the address and why.

| Target | Address the cluster uses |
|---|---|
| New kind cluster | the gateway of kind's Docker network on Linux, `host.docker.internal` with Docker Desktop |
| Docker Desktop Kubernetes | `host.docker.internal` |
| minikube (context name or the node label `minikube.k8s.io/name`) | `host.minikube.internal` |
| k3d | `host.k3d.internal` |
| k3s or another cluster whose node is this machine | the node's InternalIP, when it is one of this machine's addresses |
| Any other cluster | the server's own address when it is not a loopback address; a loopback address is refused |

A model server on another machine is used at the address it was given, and the cluster's nodes must be able to reach that
host and port (a firewall, or a server bound to its own loopback address only, blocks it). The rest of this section and
the `OLLAMA_HOST=0.0.0.0` advice apply only to a server on this machine.

Ollama listens only on 127.0.0.1 unless `OLLAMA_HOST=0.0.0.0` is set, and then the cluster cannot reach it. The install
waits for the model server to turn Ready; when it does not, the hint names the address it tried. On Linux add
`Environment="OLLAMA_HOST=0.0.0.0"` in a systemd override (`sudo systemctl edit ollama`) and restart Ollama; on Windows set
`OLLAMA_HOST=0.0.0.0` as a user environment variable and restart Ollama; on macOS run `launchctl setenv OLLAMA_HOST 0.0.0.0`
and restart it.

## Try a release candidate

A maintainer can publish chosen release candidates. To install one, name its version:

```sh
kmctl install --version X.Y.Z-rc.N
```

kmctl looks up the candidate's prerelease on GitHub, downloads its installer manifests and checks them against
the same checksum and keyless signature as a final release, and takes the chart and images from GHCR at that
version. It names the candidate on its first line ("Installing Kubemoot X.Y.Z-rc.N (a release candidate, for
testing)"). A candidate that is not published, or is still a draft, is refused with nothing changed: ask a
maintainer to publish it, or use `--source` with `--manifests` for a registry you can reach. Without `--version`,
the install takes the newest final release, never a candidate, and `--source` still wins over GHCR.

## Test an unpublished candidate from your own registry

A candidate's chart and images can sit in a registry of your own (a Harbor, a cloud registry), pulled with a
pull-only account. Point kmctl at the registry project, the Docker config file that holds the account, and the
installer manifests of the candidate (a Kubemoot checkout's `quickstart` directory at its commit):

```sh
kmctl install --version X.Y.Z-rc.N --source oci+http://registry.example.com/kubemoot \
  --insecure-registry --registry-auth ~/.config/kubemoot/pull.json --manifests ./quickstart
```

`--registry-auth FILE` is a Docker `config.json` with an `auths` entry for the host of `--source`, and it is valid
only with `--source`. kmctl reads it, never prints it, and refuses the install, with nothing changed, when the
file is missing, unreadable, malformed or has no credentials for that host (a credential helper is not read).
It then:

- gives the file to Helm (`--registry-config`) for the chart pull, and writes the credentials nowhere else on disk;
- stores them as the pull secret `kubemoot-registry-auth` in the `kubemoot` namespace and names it in the chart's
  `imagePullSecrets`; the operator copies it into each crew namespace it makes.

`--insecure-registry` is for a registry on plain HTTP (`oci+http://`) or with a certificate your machine does not
trust. The nodes pull the images, so they need to know that too:

- **A new kind cluster:** kmctl makes it with containerd's `certs.d` enabled and writes a `hosts.toml` for the
  registry into each node (pull and resolve, TLS not verified).
- **Docker Desktop Kubernetes:** it cannot pull from a private registry, and kmctl cannot change it. kmctl stops at the
  plan, even with `--yes`, and suggests a new kind cluster. A public registry with credentials and a verified certificate needs nothing.

- **Any other existing cluster:** its nodes must allow the registry themselves. kmctl warns and goes on.

Run with `--dry-run` first: the plan shows a Registry row and a Not verified row, and never shows the credentials.

## Add observability

Observability (Grafana, Prometheus, Tempo) is not installed, and Kubemoot runs without it. The operator
chart already renders PodMonitors (`metrics.podMonitor`) when the cluster serves the PodMonitor API, and
Kubemoot's dashboards as ConfigMaps (`grafana.dashboards`) for Grafana's dashboard sidecar. Adding
Prometheus and Grafana to the cluster (for example kube-prometheus-stack) is therefore enough to see
metrics and dashboards; set `metrics.podMonitor.labels` to the label your Prometheus selects monitors by
when it is not the default.

## When it finishes

The last step, "Checking that the crew is ready", is a readiness check by state, never a call to the model: the
starter crew reports Ready, each of its agents is up, and the model server answers and lists the chat model and
the embedding model the crew uses. Then the install prints the result and the next steps:

```text
── Kubemoot X.Y.Z is installed (kind-kubemoot) ───────────────────────────────

  Context  kind-kubemoot (your current context is unchanged)
  Models   chat qwen3:8b-kubemoot, embeddings nomic-embed-text
  Record   STATE_DIR/kind-kubemoot.state

── Next steps ─────────────────────────────────────────────────────────────────

  1. Ask the crew a question. The first answer loads the model, so allow a
     minute or two.
       kmctl --context kind-kubemoot conversation ask hello 'Why does chilling chocolate chip cookie dough overnight make better cookies?' -n hello
     Other questions to try:
       If a ship has every plank replaced over time, is it still the same ship?
       A third question?
```

The question in step 1 is picked at random on each install from the crew's `kubemoot.ai/example-questions`
annotation (a JSON array, or one question per line), and two more are listed. Commands print on lines of their own and
never wrap, so you can copy them. They carry `--context`, because your current kubectl context is unchanged, and
they name the path kmctl was run from when `kmctl` is not on your PATH. The steps that follow are the dashboard, the
model file and removing everything. [After You Install](../next-steps/) walks through each.

`--ask "QUESTION"` is opt-in. It adds a last step that puts the question to the crew and waits for the answer, up to
`--ask-timeout`, and the install fails if the crew does not answer. Use it in CI. Without it, no call reaches the model
during the install, so the model loads into accelerator memory on your first question.

## The CPU model

With no accelerator, or when you pick "A small model on the CPU in the cluster", the install runs Ollama in the
cluster with `granite4.1:3b`. Answers are slow, and the plan says so. Plan for the downloads, which the Downloads row
sums before anything starts:

| Download | Size |
|---|---|
| The model server image (`ollama/ollama`) | about 3.47 GB |
| The chat model (`granite4.1:3b`) | about 2.1 GB |
| The embedding model (`nomic-embed-text`) | 274 MB |

That is about 5.8 GB: a few minutes on a fast connection, and longer on a slower one. The install starts the
model server's download early, while it sets up the message bus and the document store, so the step "Downloading the
model server" often has little left to wait for. Its live line names what is downloading ("downloading the model
server image (about 3.47 GB, this takes a few minutes)", then the embedding model, then the chat model). A host
Ollama that already holds the models downloads nothing.

### Why this model

The CPU default is `granite4.1:3b` (IBM, Apache 2.0) because, in a comparison of small CPU models on crew questions, it gave the most correct answers without repeating the question back, and it calls tools: the guide used its signal tool on every question. The default favors answer quality over speed. A user who wants faster replies can pick another model with `--model`. The comparison ran six crew questions per model through the hello crew on one laptop CPU (WSL, Ollama 0.40.21), and scored each answer for correctness and for echoing the question or looping:

| Model | Mean time | Correct of 6 | Echo or loop |
|---|---|---|---|
| `qwen2.5:1.5b` | 36 s | 3 | 4 echoed, 2 hit the 1,024-token limit |
| `granite4.1:3b` | 46 s | 5 | none |
| `phi4-mini` | 55 s | 5 | all 6 echoed |
| `qwen3:4b-instruct` | 61 s | 5 | the guide stood aside on all 6 |

Granite is about 10 s slower than `qwen2.5:1.5b`. With the embedding model loaded, the in-cluster Ollama's working set is about 5.9 GB, inside its 7 GiB limit. These figures come from one machine, so times on yours will differ.

### The CPU trial profile

What differs from an accelerator deployment, so you can judge Kubemoot's speed and a crew's size by the right yardstick:

| | CPU trial | Accelerator deployment |
|---|---|---|
| Model server | Ollama | vLLM is the default; Ollama is supported |
| Model size | 1-3B parameters (`granite4.1:3b` here) | 8B-32B+ per role, sized to accelerator memory |
| Agents per crew | Two (a coordinator plus one Tooler) | As many as the crew's domain needs |
| Answer latency | Slower, dominated by CPU inference | Faster, bounded by accelerator inference |
| Concurrent discussions | One at a time | Several, bounded by accelerator capacity |

You installed an operator, applied a crew and asked it a question, all declaratively. The placement service chose the
server and model for every call, the coordinator selected the one Tooler that fits the question, the Tooler answered from
its own knowledge, and the answer was **settled by the crew** rather than asserted by one model (see
[consensus signal](../../concepts/signals-and-protocol/)). It is the same protocol an accelerator deployment runs; only the
model size, the crew size and the clock differ. For the accelerator-backed deployment on your own cluster, see
[Installation](../installation/). The Moot `hello` (`quickstart/crew/moot.yaml`) is cluster scoped and makes the namespace
`hello`; deleting the Moot deletes the namespace, the crew and their data. It sets `spec.door.access.allowAnonymous: true`,
because this is a local, single-user try-out and a kind cluster's kubeconfig has no bearer token for `kmctl` to present;
to ask a door that requires a caller, see
[signing in with a certificate](../../reference/kmctl/#signing-in-with-a-certificate), and
[Who is asking](../../concepts/who-is-asking/#identity-is-required-by-default) to require one.

## Troubleshooting

- **The answer says no agent contributed.** The small model in the CPU trial sometimes stands aside. Ask again with
  `kmctl conversation ask`.
- **The NATS or Ollama pod stays `Pending`.** NATS keeps its stream, and Ollama its models, on a PersistentVolumeClaim, so
  the cluster needs a default StorageClass. `kind` provides one.
- **Ollama restarts or is killed.** The node needs 10 GB free; on a smaller node the kernel kills Ollama while it loads
  the model.
- **A pod shows `ImagePullBackOff`.** Check that the node can reach `ghcr.io`, and that it runs on amd64.
- **A pod shows `exec format error` in its log.** The release images are `amd64` only, so on an `arm64` node the image
  pulls but the container does not start. The [Roadmap](../roadmap/#images-for-arm64) tracks `arm64` images.
- **"Kubemoot is already installed".** `kmctl install` does not install over an existing install. Remove it with
  `kmctl uninstall`, or pass `--rerun` to go on into the install kmctl recorded and upgrade it in place.

## Docker Desktop

A new kind cluster is the supported target on Docker Desktop. The public release pulls from GHCR with nothing to set up, and kmctl names the host as `host.docker.internal`, so the
cluster reaches Ollama.

Docker Desktop's Kubernetes cannot pull from a private registry or one with an untrusted certificate, even when Docker is
logged in to it: its nodes pull through Docker's registry mirror, which kmctl cannot configure. When you combine
`--source` with a private registry and that target, kmctl stops at the plan, even with `--yes`, changes nothing and suggests a new kind cluster, which
kmctl does set up to pull (see
[Test an unpublished candidate from your own registry](#test-an-unpublished-candidate-from-your-own-registry)).
Choose "A new kind cluster" in the first question, or pass `--new-kind`.

On a Mac with Apple silicon, turn on Rosetta in Docker Desktop (Settings, General): the images are amd64.

## Uninstall

`kmctl uninstall` removes what the install recorded, in the same layout as the install, and asks before it deletes (without a terminal, pass `--yes`):

```sh
kmctl uninstall --context kind-kubemoot     # remove that install
kmctl uninstall --plan                      # show the plan and stop
kmctl uninstall --yes                       # no confirmation
```

The plan lists what goes and what stays. For a kind cluster the install made, the whole cluster is deleted:

```text
── What the uninstall will do ─────────────────────────────────────────────────────────────────────

  Cluster     delete the kind cluster kubemoot, and everything in it, including anything added
              since the install
  Ollama      remove qwen3:8b-kubemoot; the model it was made from stays
  Model file  keep CONFIG_DIR/model.yaml (yours to delete)
  Record      forget the install record
```

On a cluster the install did not make, it removes only Kubemoot's parts and keeps the cluster, with grouped steps. It
removes Kubemoot's objects first (the crew and its Moot), then the Helm charts, and waits until the Kubemoot
definitions (CRDs) are gone before it deletes the namespaces. A component that was there before the install, such as
the document store (CloudNativePG), stays, and the plan says so ("Keeps"):

```text
  ┌  Kubemoot from prod
  │
  │  removing the crew in hello
  │  removing the Moot hello
  ◇  Removing the starter crew and its Moot                                                   0:01
  │  uninstalling kubemoot-operator
  │  uninstalling nats
  │  removing the kubemoot.ai custom resource definitions
  ◇  Uninstalling Kubemoot and the message bus                                                0:01
  │  deleting the namespace nats
  │  deleting the namespace hello
  ◇  Deleting Kubemoot's namespaces                                                           0:01
  │  forgetting the install record
  ◇  Forgetting the install record                                                            0:01
  │
  └  Removed in 0:09
```

Uninstall is idempotent. Run it again, or against a context that is gone, and it says "Nothing to remove" and changes
nothing. A failed step shows the same cause, details and log file as the install. `--keep-cluster` empties a kind
cluster the install made and keeps it, `--include-others` also removes Moots the install did not create, and
`--timeout` bounds each deletion. The model file and Ollama's base models stay, and the closing "Next steps" give the
commands to delete them yourself. When the install made a configured model variant, uninstall removes it, and where
Ollama cannot, the steps print `ollama rm`.

The cluster's own Ollama is removed with its models volume. The uninstall waits while the operator removes what it keeps
outside the cluster objects: the operator keeps a Secret named `kubemoot-vectorstore` in each namespace that uses the
vector store, and a finalizer on it holds the Secret until the operator has dropped the namespace's schema and role. The
last RAGSource or EmbeddingModel of a namespace therefore stays until that drop is done. If the vector store is down, the
deletion waits until the store answers again. To get out of it by hand, with the store gone for good, remove the finalizer
of the Secret:
`kubectl patch secret kubemoot-vectorstore -n NAMESPACE --type=merge -p '{"metadata":{"finalizers":null}}'`. The schema
of that namespace then stays in the store.

Next: [After You Install](../next-steps/)
