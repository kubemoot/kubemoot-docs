---
title: "Install with kmctl"
weight: 20
description: "One command brings up Kubemoot on one machine: it finds your accelerator, suggests a model that fits, and ends with a crew that is ready to answer."
---

`kmctl install` installs Kubemoot on one machine from the published charts: the operator, NATS
(the moot's message bus, always installed) and a starter crew named `hello`. It needs `kubectl` and
`helm`, and `docker` and `kind` for a new kind cluster. It runs on Linux, macOS and Windows (PowerShell; WSL works too).

```sh
kmctl install
```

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

**Linux.** Install Docker Engine and Ollama, then helm (`curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash`),
kind (the release download line in [kind's quick start](https://kind.sigs.k8s.io/docs/user/quick-start/#installation)) and
kubectl. Do not use `sudo` for `kmctl install` itself. Check with the same four commands.

## What it asks

1. **Where to install.** A new kind cluster named kubemoot (the default), or one of your kubectl contexts
   (the menu marks yours "your current kubectl context"). Every install can be removed with
   `kmctl uninstall --context NAME`: it removes what the install added, and for a new kind cluster it
   deletes the cluster. A context that already has Kubemoot is listed with its version when kmctl can read
   it ("already has Kubemoot 0.97.0; kmctl does not install over it"), read from the `kubemoot-operator`
   Helm release, else from the operator Deployment's image tag. Picking it gets the refusal. A context that
   does not answer says why (a timeout reads "did not answer in 3 s"): Docker Desktop's context asks you to start Docker Desktop and turn on its
   Kubernetes (Settings, Kubernetes), a `kind-*` context asks you to start Docker (Docker Desktop, or the
   Docker engine in WSL). A new kind cluster also needs Docker running, and the install stops with that
   message before it changes anything.
2. **Which model server.** Where the crew's models run, named by the server and where it runs: "Ollama 0.9.1
   on this machine (http://localhost:11434)" (the version is read from the server and left out when it does not say), or "A small model on the CPU in the cluster (answers will be
   slow)". The menu says "Next you choose the model it runs."
3. **Which model.** With Ollama, the question "Which model should the crew use?".

In the menus, Esc goes back to the previous question with your last answer preselected, and what follows it is
read again (a changed target is checked again, a changed server's models are read again). Esc on the first question
does nothing, and Esc while a list is filtering clears the filter first. Ctrl-C quits. With `--plain`, type `b` at a
prompt to go back. `--yes` asks nothing.

With `--plain` the same wording prints as a line above each question. More model servers can be added to
the model file later, and Kubemoot picks one per call.

Before anything changes, it shows a summary in plain words: where it installs, the Kubemoot version that will run
(and the kind node image for a new kind cluster), the accelerator it found, the model server, the model (with the memory it uses and its download size), the memory needed ("needs 3.0 GiB; 20.1 GiB free", or "needs 3.0 GiB; Docker may use 2.0 GiB" when Docker's limit is the smaller), and what is and is not installed.
The memory line says which memory limits it: the nodes' allocatable memory for an existing context, and for a new kind
cluster the machine's free memory against what Docker may use.

A question that a flag or `--yes` answers draws no menu. The install prints one line for it instead, naming the
flag that sets it, for example `Model: qwen3:8b (suggested; set with --model)`. Ctrl-C at a question prints
"Cancelled. Nothing was changed." and exits 130. `--version` and `--manifests` exclude each other (a release candidate
takes both, with `--source`), and manifests of an older release are refused with the version found.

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
| CPU only | `qwen2.5:1.5b` | |

This is a suggestion, not a limit. Any name you type is accepted if it is a valid Ollama name (no spaces); one outside
the list is flagged as not tested with Kubemoot. Picking a model that will not fit asks "Download anyway?" (the default
is No, and the list comes back). `--model NAME` answers the question up front and is allowed to name a model that will
not fit, with the same warning; `--yes` takes the recommended model and draws no menu (`--plain` asks the question as a
plain line prompt that shows the default, `Enter a number between 1 and 5 [1]:`). Models already on your Ollama appear too, except embedding
models, with those that can call tools first.

When Ollama lacks the model, the install downloads it first, shows the progress, and states the download
size before it starts. If the download fails, the install stops before it changes the cluster and says
how to retry (`ollama pull NAME`, then `kmctl install` again). `--download-timeout` sets how long it may take.

With an NVIDIA GPU and no model server on the machine, the install says so and offers two choices: stop,
so you can install Ollama from <https://ollama.com/download> and run `kmctl install` again, or run the
small CPU model in the cluster (slow).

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

The cluster must reach the model server on this machine, and the install picks the address by the target, before it
writes `model.yaml`. The plan (and `--dry-run`) prints the address and why.

| Target | Address the cluster uses |
|---|---|
| New kind cluster | the gateway of kind's Docker network on Linux, `host.docker.internal` with Docker Desktop |
| Docker Desktop Kubernetes | `host.docker.internal` |
| minikube (context name or the node label `minikube.k8s.io/name`) | `host.minikube.internal` |
| k3d | `host.k3d.internal` |
| k3s or another cluster whose node is this machine | the node's InternalIP, when it is one of this machine's addresses |
| Any other cluster | the server's own address when it is not a loopback address; a loopback address is refused |

Ollama listens only on 127.0.0.1 unless `OLLAMA_HOST=0.0.0.0` is set, and then the cluster cannot reach it. The install
waits for the model server to turn Ready; when it does not, the hint names the address it tried. On Linux add
`Environment="OLLAMA_HOST=0.0.0.0"` in a systemd override (`sudo systemctl edit ollama`) and restart Ollama; on Windows set
`OLLAMA_HOST=0.0.0.0` as a user environment variable and restart Ollama; on macOS run `launchctl setenv OLLAMA_HOST 0.0.0.0`
and restart it.

## Try a release candidate

A maintainer can publish chosen release candidates. To install one, name its version:

```sh
kmctl install --version 0.98.0-rc.66
```

kmctl looks up the candidate's prerelease on GitHub, downloads its installer manifests and checks them against
the same checksum and keyless signature as a final release, and takes the chart and images from GHCR at that
version. It names the candidate on its first line ("Installing Kubemoot 0.98.0-rc.66 (a release candidate, for
testing)"). A candidate that is not published, or is still a draft, is refused with nothing changed: ask a
maintainer to publish it, or use `--source` with `--manifests` for a registry you can reach. Without `--version`,
the install takes the newest final release, never a candidate, and `--source` still wins over GHCR.

## Test an unpublished candidate from your own registry

A candidate's chart and images can sit in a registry of your own (a Harbor, a cloud registry), pulled with a
pull-only account. Point kmctl at the registry project, the Docker config file that holds the account, and the
installer manifests of the candidate (a Kubemoot checkout's `quickstart` directory at its commit):

```sh
kmctl install --version 0.98.0-rc.67 --source oci+http://registry.example.com/kubemoot \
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
- **Docker Desktop Kubernetes:** kmctl cannot change the node. Add the registry host to Settings, Docker Engine:

  ```json
  "insecure-registries": ["registry.example.com"]
  ```

- **Any other existing cluster:** its nodes must allow the registry themselves. kmctl warns and goes on.

Run with `--dry-run` first: the plan lists each of these steps and never shows the credentials.

## Add observability

Observability (Grafana, Prometheus, Tempo) is not installed, and Kubemoot runs without it. The operator
chart already renders PodMonitors (`metrics.podMonitor`) when the cluster serves the PodMonitor API, and
Kubemoot's dashboards as ConfigMaps (`grafana.dashboards`) for Grafana's dashboard sidecar. Adding
Prometheus and Grafana to the cluster (for example kube-prometheus-stack) is therefore enough to see
metrics and dashboards; set `metrics.podMonitor.labels` to the label your Prometheus selects monitors by
when it is not the default.

## When it finishes

The install ends on a readiness check, never a call to the model: the starter crew reports Ready, each of its
agents is up, and the model server answers and lists the chat model and the embedding model the crew uses. It then
prints the command to try first (`kmctl --context CONTEXT conversation ask hello "QUESTION" -n hello`, with one of the
example questions the crew suggests in its `kubemoot.ai/example-questions` annotation (a JSON array, or one question per line),
picked at random on each install, and two more listed as "Other questions to try"; the first answer loads the model and can take a minute or two, later answers are faster), the kubectl
context it used (your current context is unchanged, so pass `--context`), the models the crew uses, where the model
file is (and that more model servers can be added there), and how to remove everything (`kmctl uninstall`).
Commands are printed on lines of their own and never wrap, so they can be copied. When `kmctl` is not on your PATH,
the printed commands name the path kmctl was run from.

For CI, `--ask "QUESTION"` adds a last step that puts the question to the crew and waits for the answer, up to
`--ask-timeout`.

`kmctl uninstall` removes what the install recorded, including the model server and models the file made.
The file itself stays, and the output lists it.

`kmctl install --dry-run` shows the whole plan, including what it would download and write, and changes
nothing.

Next: [After You Install](../next-steps/)
