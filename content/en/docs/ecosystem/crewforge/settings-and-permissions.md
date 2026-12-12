---
title: "Settings and permissions"
weight: 50
description: "Every CrewForge setting, and the cluster permissions each feature needs."
---

## Settings

Open **Settings** in VS Code and search for `crewforge`.

| Setting | Default | Meaning |
|---|---|---|
| `crewforge.kubeconfig` | empty | Path to a kubeconfig file. Empty uses `KUBECONFIG`, then `~/.kube/config`. |
| `crewforge.context` | empty | Kubernetes context to use. Empty uses the kubeconfig's current context. |
| `crewforge.namespaces` | `[]` | Show crews, and the Moots that own these namespaces, only in these namespaces. Empty reads the namespace of the kubeconfig context, and falls back to every namespace when the context sets none or that namespace holds no crews. A list you set wins, and `*` shows every namespace you can read. |
| `crewforge.streamTimeoutSeconds` | `600` | Longest a single turn may stream before CrewForge gives up on it. The minimum is 60. |
| `crewforge.operatorNamespace` | `kubemoot` | Namespace of the Kubemoot operator, whose report service `kubemoot-operator-report` serves a crew's memory export to the memory view. |
| `crewforge.tokenServiceAccount` | empty | `NAMESPACE/NAME` of a ServiceAccount to mint a ten-minute token for when you ask a crew, for a kubeconfig that signs in with a client certificate and so has no bearer token. You need `create` on `serviceaccounts/token` for it; the crew then sees that ServiceAccount as the caller. Empty sends the kubeconfig's own token. Memory does not use it: memory reads and changes go through the reports API with your own access. Only a door that checks who is asking (a Moot's `spec.door.access`) uses it. |
| `crewforge.oidcClientId` | `crewforge` | The client id CrewForge signs you in with at the identity provider a Moot names in `spec.door.access.oidc`. See [Sign in to a Moot that checks who is asking](#sign-in-to-a-moot-that-checks-who-is-asking). |
| `crewforge.tokenAudiences` | `[]` | Audiences the minted token is bound to, for a crew that lists `tokenAudiences` in `spec.discussion.access`. Used only with `crewforge.tokenServiceAccount`. |
| `crewforge.dashboardService` | empty | The Kubemoot dashboard's Service as `namespace/name:port`. CrewForge reads it through the Kubernetes service proxy, read-only, for thread counts, discussion failures, fitness scores, and archived iterations. Empty finds the Service labelled `app.kubernetes.io/part-of=kubemoot` whose `app.kubernetes.io/name` is `dashboard` (the operator chart's subchart) or `kubemoot-dashboard` (a standalone install). Add an optional base path, `namespace/name:port/base`, when the dashboard serves under a path such as `/dashboard`. |
| `crewforge.yamlFormat` | `yaml` | How Show Live YAML, Show Source YAML, and Compare with Live write an object. `yaml` is block YAML. `kyaml` is KYAML, the strict YAML subset `kubectl get -o kyaml` prints: every string quoted, maps in `{ }`, lists in `[ ]`. KYAML is still valid YAML. |
| `crewforge.dashboardUrl` | empty | The address of the [Kubemoot dashboard](../../../operating/dashboard/) for this cluster. **Powered by Kubemoot** in a chat opens it, and **Open in the Moot** appears under an answer only when this is set. Behind a `kubectl port-forward`, use the local address. Empty makes **Powered by Kubemoot** open this setting. |

The Kubemoot dashboard is optional. Without it, the parts of the crew and fitness
dashboards that come from it (discussion counts, agent failures, judge scores, and the
results workbook download) say they are not available.

## What your account needs

CrewForge acts as you. Each feature needs only the permissions below, and a part that
cannot be read says so instead of failing the whole view.

**Browse crews and chat**

- To list the Moots: `list` on `moots` in the `reports.kubemoot.ai` group, which the
  operator chart grants to signed-in users. The operator then lists as you only the Moots
  whose namespace you may view (`get` on crews there), so you need no cluster-wide right
  on `moots`. Where that API is not installed, CrewForge needs `list` on `moots.kubemoot.ai`.
- `list` on `crews.kubemoot.ai`, in the context's namespace, in each namespace of
  `crewforge.namespaces`, or cluster-wide when the setting is `*` or the fallback to every
  namespace applies.
- `get` on `services`, `list` on `pods`, and `create` on `pods/portforward` in the crew's
  namespace, to ask and to stream the answer. CrewForge reaches the crew's discussion
  gateway through a port-forward and sends your kubeconfig's bearer token with each request.
- `get` on `endpoints` in that namespace, to tell whether the crew's discussion gateway
  is running.

**Explore a deployed crew**

- `get` and `list` on `agents`, `promptmodules`, `skills`, `mcpservers`, and
  `crewschedulingpolicies`. A kind you may not read shows as a warning under the crew.
- `delete` on those kinds and on `crews`, to undeploy a crew whose source is not open.

**Stop, pause, resume and delete a conversation**

- The same `get` on `services`, `list` on `pods`, and `create` on `pods/portforward` as
  chat. The owner of a conversation needs nothing more.
- For another caller's conversation, `update` (stop, pause, resume) or `delete` on
  `crews/conversations` in the crew's namespace, which the ClusterRole
  `kubemoot-conversation-controller` grants. Nobody is bound to it by default.

**Crew memory**

- `get` on the Crew, which the operator's report service checks for your token.
- `get` on `services`, `list` on `pods`, and `create` on `pods/portforward` in the
  operator's namespace (`crewforge.operatorNamespace`), to reach the report service.

**Develop crews**

- `get` and `list` on the Kubemoot kinds a source renders.
- `patch` on `crews`, to record the deploy annotations.
- `create` on `crewfitnesses` and `crewfitnesssuites`, to start a fitness run.
- Whatever `helm` or `kubectl` need to deploy: typically `create`, `patch`, and `delete`
  on the objects a source renders, in the namespaces you deploy to.
- `get` on `helmreleases.helm.toolkit.fluxcd.io` (optional) to show the state of a
  crew that Flux manages. Without it the tree says it cannot read it.

**Dashboards** (each optional)

- `get` on `services/proxy` of the Kubemoot dashboard, and `list` on `services` to find
  it.
- `list` on `deployments`, or `get` on the Crew CRD, to find the operator's version.
- `patch` on `crewfitnesssuites`, and `delete` on `crewfitnesses`, for Pause, Resume,
  and Stop.

## How Ask reaches the crew

**Ask** reaches the door of the crew's Moot over a port-forward to its pod, the way `kubectl
port-forward` does, and sends your kubeconfig's bearer token with each request. (The API
server's service proxy would strip it.) CrewForge reads the Moot's `status.doorAddress`,
forwards to that Service, and names the crew in every request
(`/api/v1/discussions/<crew>`). The Moot's `spec.door.access` decides who may ask, so the
door uses the token to know who you are and keeps each conversation for the caller that
started it.

Every crew has a Moot, and a crew's Moot is the Moot whose `status.namespace` is the crew's
own: the operator creates one when none is declared. Until it exists, CrewForge reports "the
Moot is being created" and sends nothing, and a Moot that has no door address yet is reported
as not ready. The port-forward needs `get` on services, `list` on pods, and `create` on
`pods/portforward` in the crew's Moot, and the Moot that owns that space must be listable:
through the reports API (which needs `get` on crews there), or, without it, `list` on `moots`.
An account that may not read the Moot sends nothing, and the message says what it needs.

Behind a Moot's door, the chat's conversation list covers every crew of the Moot, not one. A
conversation belongs to the Moot and may continue with another crew, so each entry names the
crews that answered it (from the door's `GET /api/v1/conversations`), and a conversation
begun with one crew goes on with the crew whose chat you are in. While the Moot is being
created, the list is the crew's own.

## Who the crew sees

CrewForge sends your kubeconfig's bearer token to the crew. A crew that sets
`spec.discussion.access` uses it to know who is asking and keeps each conversation for the
caller that started it; a crew that sets nothing stays open and ignores it. CrewForge
never shows or logs the token. See [Who is asking](../../../concepts/who-is-asking/).

A kubeconfig that signs in with a client certificate has no bearer token. When the crew
requires one, set `crewforge.tokenServiceAccount` to a ServiceAccount you may mint tokens
for, and `crewforge.tokenAudiences` when the crew lists `tokenAudiences`. The Kubernetes
audit log records who minted the token. A refusal says which part is missing: the crew
requires a token (401), your identity may not use the crew (403), or the conversation is
not yours (404).

## Sign in to a Moot that checks who is asking

A Moot whose `spec.door.access.oidc` names an identity provider (`issuerURL`, `audience`,
and optionally `caBundle`) accepts people who sign in there. The sign-in belongs to the
Moot's door audience, so one sign-in covers every crew of the Moot. The provider must be an
HTTPS URL.

Open the chat: the page shows **Sign in** instead of an input, with an (i) that says what it
does. Press it and CrewForge asks you to approve the provider, the audience, and the crew you
asked from. A Moot is writable by anyone with rights in it, so CrewForge never asks a
provider for a token unasked. The approval is kept with the sign-in, and a Moot that later
names another audience or certificate authority asks again. CrewForge then opens your browser
at the provider with the authorization code flow and PKCE, and returns to a one-time
listener on `127.0.0.1` (a random port, closed after the first answer; a request with a wrong
`state` or another Host is refused). It sends your ID token as the bearer to that Moot's door
only. The kubeconfig is still how CrewForge reaches the cluster, and Kubernetes never sees
you.

The palette and the Moot page also offer **CrewForge: Sign In to a Crew Identity
Provider...** and **Sign Out of a Crew Identity Provider...**, the same flow the chat page
uses.

- **Where the sign-in lives.** In VS Code's secret storage (your operating system's
  keychain), one sign-in per provider, client id, and door audience. It renews with the
  refresh token before it ends; when it cannot, the page asks you to sign in again. Nothing
  is written to settings or workspace state.
- **Signing out.** Run **CrewForge: Sign Out of a Crew Identity Provider...**, or use the
  Accounts menu (**CrewForge Crew Sign-in**).
- **Moots that take Kubernetes tokens** (a Moot with no `oidc` block) need no sign-in.
- **Remote windows (WSL, SSH, containers).** The extension host runs where the code is and
  the browser runs on your machine, so CrewForge asks VS Code for the address your browser
  can reach (`vscode.env.asExternalUri`). VS Code forwards the port, and CrewForge sends that
  exact address as the `redirect_uri` in both the authorization request and the token
  exchange. In WSL it is `http://localhost:<port>/callback`, usually on a different port than
  the listener's own. The listener binds only `127.0.0.1` and answers only requests whose
  Host is `127.0.0.1` or `localhost` with its own port or the forwarded one, so `localhost`
  must reach it through VS Code's forwarder; do not run another service on the forwarded port.
  A window that forwards to anything else (a public HTTPS address, as in Codespaces) is
  refused with a message, because the callback would leave the loopback.

### What to add at the identity provider

Register CrewForge as a public client (no secret) with the id in `crewforge.oidcClientId`
(default `crewforge`). Allow a loopback redirect on any port
(`http://127.0.0.1:<port>/callback` in a local window, `http://localhost:<port>/callback` in
a remote one), and let it ask for the scopes `openid profile email groups offline_access`.
CrewForge also asks for the door's audience through Dex's cross-client scope
`audience:server:client_id:<audience>` (skipped when the client id is the audience), so the
door's client must list `crewforge` as a trusted peer.

Dex accepts a loopback redirect on any port and any path only for a public client that lists
**no** `redirectURIs`. A client that lists any gets an exact-match check, and a random port
never matches it. Leave `redirectURIs` out of the CrewForge client. If an install must list
redirect URIs, use a provider that supports RFC 8252 loopback ports.

```yaml
staticClients:
  - id: crewforge
    name: CrewForge
    public: true                # no redirectURIs: Dex then allows any loopback port
  - id: kubemoot-door           # the audience the Moot names
    name: Kubemoot door
    secretEnv: DOOR_CLIENT_SECRET
    trustedPeers: [crewforge]
```

## Reading and changing memory

When the operator serves its aggregated report API (`reports.kubemoot.ai`, a chart value),
CrewForge reads the export through the API server with your own kubeconfig, whatever it
signs in with (a client certificate, OIDC, or a token): no port-forward and no ServiceAccount
token. Kubernetes RBAC decides: you need `get` on the Crew, and the API server's own check of
the report path, which the operator chart's `reports-api` ClusterRole grants. An absent or
not-ready report API is not an error: CrewForge falls back to the way below. Any other
failure, such as the API server refusing your credentials, is reported and does not fall
back.

Otherwise CrewForge reads the export from the operator's report service
(`GET /memory-export/{namespace}/{crew}`) through a port-forward to the operator's pod, with
your kubeconfig's bearer token. You need `get` on the Crew, plus `get` on services, `list` on
pods, and `create` on `pods/portforward` in the operator's namespace (`kubemoot`; set
`crewforge.operatorNamespace` otherwise). The port-forward is plain HTTP, so with
`crewforge.tokenServiceAccount` set and no report API, memory is refused instead of sending a
minted token over it. When the kubeconfig has no token, the memory page says so and offers
**Choose a ServiceAccount...** (it lists the ServiceAccounts in the crew's Moot and where
the operator is installed that you may create tokens for, and keeps your pick in that
setting) and **Open Setting**. An operator without the endpoint is reported as too old.

## Acting on conversations

The owner of a conversation stops, pauses, resumes or deletes it without a reason. An
operator acting on someone else's conversation needs the
`kubemoot-conversation-controller` role, and CrewForge asks for a reason (1 to 200
characters) when the gateway says it is needed. The reason goes to the crew as the
`Kubemoot-Access-Reason` header, and the crew records the use in its audit log. A refusal
says which part is missing: no token (401), an identity that may not use the crew (403),
a conversation that is not yours or not there (404), nothing running or still running
(409), or a store that failed (500). The endpoints and the owner rule are in
[Conversations, turns, and threads](../../../concepts/conversations-turns-and-threads/#stopping-pausing-resuming-and-deleting-a-conversation).

## Live updates

The chat's live updates need no permission beyond chat's. CrewForge reads the crew's
conversation event stream (`GET /api/v1/discussions/{crew}/events`, server-sent events)
through the same port-forward and token, once per crew. An event says only that a
conversation has something new; it carries no content. A dropped connection reopens and
resumes after the last event received (`Last-Event-ID`). The crew sends a caller events only
for the conversations that caller owns, and no client reads NATS.

## The boundary CrewForge keeps

Deleting a conversation is a request to the crew's discussion gateway, not a write by
CrewForge: the crew erases its own stores.

CrewForge's own writes to the API server are Kubemoot custom resources only: the
annotations on a Crew, the fitness runs it starts, deleting a crew's Kubemoot objects
when you undeploy one, and creating or deleting a Moot (**New Moot...**, **Delete
Moot...**, which needs `create` on `moots`, or `delete` on that one Moot, the right the operator chart's "Moot owner" ClusterRole (`mootOwners` in the chart values) grants for a named Moot). Deploying otherwise runs your own `helm` and `kubectl`.

CrewForge never creates, changes or deletes a namespace, manages Jobs, touches resources that are not
Kubemoot's, or implements cleanup or lifecycle logic. The
[operator](../../kubemoot-controller/) owns namespace lifecycle, garbage collection, Job
management, and cascading cleanup, through finalizers and owner references, even when
CrewForge started the delete.

## What CrewForge records on a deployed crew

A deploy from CrewForge annotates the Crew so later deploys can warn you before they
replace someone else's work.

| Annotation | Holds |
|---|---|
| `crewforge.kubemoot.ai/source` | The source's identity: `<repository>//<path>`, or `local:<folder>` outside git. |
| `crewforge.kubemoot.ai/owner` | The developer who deployed it, from git's `user.email`. |
| `crewforge.kubemoot.ai/revision` | The last commit that touched the source, with `-dirty` when it had uncommitted changes. |
| `crewforge.kubemoot.ai/channel` | `helm`, `bundle`, or `flux`. |
| `crewforge.kubemoot.ai/deployed-at` | When the deploy ran. |
