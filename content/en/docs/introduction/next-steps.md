---
title: "After You Install"
weight: 25
description: "What to do once kubectl kmoot install has finished: ask the crew a question, watch the discussion, change the model, build your own crew, and remove it."
---

`kubectl kmoot install` leaves a kind cluster with Kubemoot running and a starter crew named `hello`. The crew is a
coordinator and one specialist, `hello-guide`, and it answers general questions. The steps below go in order, and
each needs one command or one link. They use the kubectl context `kind-kubemoot`, the one the install created.

## 1. Ask the crew a question

```sh
kubectl kmoot --context kind-kubemoot conversation ask hello "Why is the sky blue?" -n hello
```

The first answer loads the model onto your accelerator and takes a minute or two. Later answers are faster. The
install printed one of the crew's example questions; the crew carries 25 in its `kubemoot.ai/example-questions`
annotation if you want more ideas:

```sh
kubectl --context kind-kubemoot get crew hello -n hello \
  -o jsonpath='{.metadata.annotations.kubemoot\.ai/example-questions}'
```

Under the answer, **How this answer was made** shows how the crew worked:

- **Subcommittee:** the agents the coordinator convened for this question.
- **Agents:** who took part and who stood aside.
- **Signals:** how each agent responded, each with its meaning: `agree` (the agent agrees with the answer),
  `concern` (the agent flagged doubt about part of its answer), `block` (the agent objected to the answer),
  `failure` (the agent could not finish) and `stand_aside` (the agent had nothing to add).
- **Models:** which models produced the answer, and how many tokens they used.

A `concern` is a normal signal. An agent raises it when it sees a gap or disagrees, and the crew works it out
before it answers. It is not an error. To ask a follow-up in the same conversation, pass the conversation id the
output printed:

<!-- not-run: ID is the conversation id the previous answer printed, which the reader supplies -->
```sh
kubectl kmoot --context kind-kubemoot conversation ask hello "Say that more simply." -n hello --conversation-id ID
```

The id can be a short prefix. See [kubectl kmoot](/docs/reference/kmoot/) for every output mode and option.

To see whether the model runs fully on the accelerator, run `ollama ps` on the machine that runs Ollama while or just
after the crew answers. When the install used `--model-server cpu`, Ollama runs in the cluster:
`kubectl --context kind-kubemoot exec -n ollama deploy/ollama -- ollama ps`. The PROCESSOR column reads `100% GPU` when the whole model sits in accelerator memory. A split
such as `40%/60% CPU/GPU` means part of the model runs on the CPU, which is slower. Choose a smaller model, or a
smaller context, in [step 3](#3-change-the-model-or-add-a-model-server) if you see a split.

## 2. Watch the discussion in the dashboard

<!-- not-run: port-forward runs until the reader stops it -->
```sh
kubectl --context kind-kubemoot port-forward -n kubemoot svc/kubemoot-operator-dashboard 8080:80
```

Open <http://localhost:8080/dashboard>. The dashboard signs you in with a Kubernetes token (see
[Signing in](/docs/operating/dashboard/#signing-in)). Look at the discussion your question started: the
messages the agents sent one another, the signals they raised, and the answer with its timing. The same page shows
the model server and which models are loaded. See the [Kubemoot Dashboard](/docs/operating/dashboard/) page for
the rest.

## 3. Change the model or add a model server

`kubectl kmoot install` wrote the model server and models to `model.yaml` in its config directory
(`~/.config/kubemoot/model.yaml`, or under `$XDG_CONFIG_HOME`). Edit that file, then apply it:

```sh
kubectl --context kind-kubemoot apply -f ~/.config/kubemoot/model.yaml
```

You can add more `ModelServer` entries to the same file, for a second machine or a hosted endpoint. Crews do not
name a server: Kubemoot picks one for each model call. See [Models in Kubemoot](/docs/reference/models/) for the
`ModelServer` and `Model` fields, and [Choosing a Model](/docs/concepts/choosing-a-model/) for how to pick.

## 4. Build your own crew

[Develop a Crew](/docs/ecosystem/crewforge/develop-a-crew/) walks through creating one in CrewForge, the VS Code
extension for Kubemoot. To understand what you are building first, read
[Crews & Agents](/docs/concepts/crews-and-agents/) and [The Moot](/docs/concepts/moot/).

## 5. Measure a crew

A fitness function scores a crew against questions with known good answers, so you can tell whether a change
helped. Start at [Fitness](/docs/fitness/).

## 6. Remove it

<!-- not-run: the install test removes Kubemoot in its own step (with --yes and a clean-cluster check); this one asks first and deletes the test's cluster -->
```sh
kubectl kmoot uninstall --context kind-kubemoot
```

`kubectl kmoot uninstall` shows what it will remove and asks first (`--plan` shows it and stops; without a terminal, pass
`--yes` to proceed). For the kind cluster the install
made, it deletes the cluster and everything in it, which includes an Ollama that runs in the cluster. When the install
used Ollama on the host, it also removes the model variant the install configured there, and the base models stay so a
later install reuses them. The model file `model.yaml` stays in both cases. Running it again prints "Nothing
to remove". [Install Reference](../install-reference/#uninstall) shows the screens and every option.

## 7. Get help

Report a problem or ask a question in the
[issue tracker](https://github.com/kubemoot/kubemoot/issues). The [Community](/docs/community/) page lists how to
contribute and how security reports are handled.
