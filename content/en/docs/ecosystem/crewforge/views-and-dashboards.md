---
title: "Views and dashboards"
weight: 30
description: "Reference for every CrewForge view, dashboard tab, chat control, and action: when to use it and what it changes on the cluster."
---

This page is the reference. For a guided tour, see
[Develop a crew in VS Code](../develop-a-crew/).

## What CrewForge changes

CrewForge applies only Kubemoot custom resources and Helm releases of them. It never
creates, changes or deletes a namespace, or any other kind of object that is not
Kubemoot's: a Moot is cluster scoped and owns one namespace, which the operator creates
with it and deletes with it, and the operator owns cleanup through finalizers and owner
references. **Add &lt;Kind&gt;...** and **Remove from Source...** change
only files of a source. Anything that deletes files, such as **Delete Source...**,
moves them to your trash. Actions that only read are marked "nothing" in the
[action reference](#action-reference) below.

## The two views

Click the Kubemoot mark in the activity bar. Two views share the side bar.

![The Kubemoot view in VS Code's side bar. The Moots view lists the helpdesk crew expanded to its groups, with Models open: three Models and the shared ollama ModelServer. Crew Sources lists the helpdesk chart, deployed in crew-helpdesk and in sync, expanded to the same groups.](../views.png)

### Moots

The Moots you may view, and the crews running in them. A Moot is a project's durable layer:
cluster scoped, named for the project, owning one namespace. CrewForge lists Moots through
the operator's reports API as you, so you see the Moots whose namespace you may view and
need no cluster-wide right on `moots` (only where that API is not installed does it read
the cluster's own list of Moots). A Moot shows by its own name, with how it stands, and
the namespace it owns when that differs from its name. A crew's Moot is the Moot whose
`status.namespace` is the crew's namespace.

The view reads "Reading Moots..." until the read ends, never "no Moots" for a read in
progress. The connection context shows in the view's description. The first items say what
CrewForge is connected to and open the **Crews Overview**; that row stays first. **Moots
Overview** in the view's menu opens the page of every Moot. Each row is a name and a short
status; a click opens the object's page, where the detail lives. A green mark means the crew can
answer: it is reconciled as declared, in phase `Ready`, and has an accelerator model to run
on. A reconciled crew whose models are away shows a warning instead, and its tooltip gives
the model catalog's reason, "waiting for an accelerator: ...". The crew answers once a model
returns; nothing needs to be deployed again.

By default the crews are nested under their Moots, which show first and open. **Show as a
Flat List** (the list icon on the title bar) lists the Moots, then one row per crew, sorted
by namespace and then name.
A row in the flat list is labeled with the crew's display name and reads
`<namespace>[/<kubernetes name when different>] · <phase>, <N> agents[, vX] · source open|no local source`.
The Kubernetes name appears only when it differs from the display name. Hover for its
namespace, labels, creation time, archetype, and status conditions.

**Group by Moot** (the list-tree icon on the title bar) nests the crews under their Moots
again. CrewForge remembers the choice for each workspace. A namespace that cannot be read
shows as an error row, "Cannot read namespace `<ns>`: `<reason>`", in both modes.

**New Moot...** (on the title bar) opens a form that asks for the Moot's name (the
project's, a valid Kubernetes name, checked as you type, with a link to the Kubernetes naming
rules) and a box, ticked by default, that lets anyone who can reach the door ask. The box is
for a try-out on your own cluster, and the same setting kmoot's scaffolded Moot carries,
with the same warning: turn it off and set an identity before anyone else can reach the
Moot's space. A kubeconfig with no bearer token, such as a kind cluster's, needs it to ask.
The form applies the Moot and opens its page. The operator creates the namespace, and the
view shows it when the operator has.

**Edit Moot** on that page opens a form of labelled fields: the name pattern for the Moot's
space (`spec.namespacePattern`, one `*` for the name; read-only once the Moot has its
space), the sign-in address, client id and the Secret that holds its key, and the same
try-out box. Fields are checked as you type, and Save and Cancel end the form. A refused
Save keeps the form open with what you typed and the reason, and the rest of the Moot stays
as it is. **Edit...** in the menu opens the live Moot's spec in a file of its own and applies
it when you save, and **Live > Open in Editor** opens the manifest.

**Delete Moot...** (in a Moot's menu) shows "Deleting" with progress until the Moot is gone,
and its page then says it was deleted. It names the Moot's crews and says that its data and the namespace it created (or was told to adopt) go with
it, then offers **Export Memory First...**, which opens each crew's memory page and deletes
nothing, or **Delete Moot and Its Data**, which sends one delete of the Moot. The operator's
finalizer then deletes the crews, their data and that namespace; a namespace the operator
only used, for the default Moot it makes for a namespace that already had crews, is kept. You need `delete` on that
Moot, and there is no way back.

Expand a crew to see every part of it, read from the cluster, in this order. A group with
nothing in it says *none*; hover a group for the rule that puts an object in it.

- **Agents**: the Agents labeled `kubemoot.ai/crew` with the crew, each with its
  discussion role, the capabilities it asks the scheduler for (never a model name), and
  whether it is ready.
- **Prompts**: the PromptModules the agents name in `promptRefs`, grouped by layer, each
  one prompt file (`CREW.md`, `AGENT.md`) with the agents that use it. A module an agent
  names that the cluster lacks shows as missing. See
  [Prompt Layers](../../../concepts/prompt-layers/).
- **Skills** labeled with the crew, in order.
- **Models**: the Models in the crew's namespace, if any, then the ModelServers they run
  on (looked up in the crew's namespace, then `kubemoot`). A crew states what it needs in
  its scheduling policy and ships no Models; the cluster's model catalog supplies them, so
  this group is empty for a scaffolded crew. Hover a Model for its model name, size,
  capability labels, and context length.
- **RAG Sources** the agents or skills name, or were matched to by keyword, and the
  crew's own, then the **EmbeddingModels** they embed with. Hover one for what it
  indexes, its chunking, its embedding model, and when it was last indexed.
- **MCP Servers** the agents or skills name, installed with the crew, or registered with
  its gateway, then the namespace's **MCPGateway** (the agents use the first one), and the
  **MCPQualityPolicy**, **MCPCatalog**, and **MCPServerReport** objects they use.
- **Tools** the agents enable. Each says which MCP server offers it and which agents
  enable it. The description and input schema come from the gateway's tool catalog, read
  through the Kubernetes service proxy; when it cannot be read, the item says so. Click a
  tool for a read-only page with all of it.
- **Policies**: the CrewSchedulingPolicy whose `crewRef` names the crew, and the
  CrewArchetype the crew runs on (`Crew.spec.archetype`). Hover a policy for what it governs.
- **Notifications**: the NotificationSinks in the namespace that fire for the crew's
  agents. The tooltip shows only the webhook's host.
- **Fitness**: the scenarios deployed with the crew, then its past runs. See
  [Live Fitness group](#live-fitness-group).
- **Deployment**: the channel (Helm, Flux, or a kubectl bundle), the chart and version,
  the release, the Flux object, what a CrewForge deploy recorded (source, revision, who,
  and when), and the operator's KubemootConfig.

An object that is not the crew's own (a ModelServer in `kubemoot`, another crew's
Model, the cluster's archetype) is marked **shared**, and its tooltip says who owns it.
CrewForge only shows it.

#### Live Fitness group

![The Moots view with the Help Desk crew expanded. Its Fitness group reads "4 scenarios, 2 runs" and lists four scenario rows and a past run.](../live-fitness.png)

The **Fitness** group lists the scenarios deployed with the crew, then its past runs.
Scenarios come from the ConfigMaps labeled `kubemoot.ai/crew=<crew>` and
`kubemoot.ai/fitness-kind=scenarios`. A key ending in `.yaml` holds CrewFitness or
CrewFitnessSuite manifests; a key ending in `.adl` or `.md` (other than `README.md`) holds
one script named after the key. The group reads `<n> scenarios · <m> runs`, plus *changed
since deploy* when an open workspace source's scenarios differ from the deployed ones. It
works with no local source open.

Runs from here always use the deployed scenarios, and the tooltips say so. The actions:

- **Run All Deployed Scenarios**: one click runs every scenario once, as a suite named
  `<crew>-all-<timestamp>`.
- **Run Scenarios...**: a multi-select pick of every scenario with its DESCRIPTION, all
  checked, then an iteration count of 1, 3, 5, 10, or another number up to 100. It starts
  one CrewFitnessSuite named `<crew>-batch-<n>-<timestamp>`, or `<crew>-all-...` when you
  keep every scenario.
- **Run This Scenario Only**: one iteration of that scenario.
- **Show Scenario Script**: opens the script.
- **Pause**, **Resume**, and **Stop**, inline on a run in progress.

Select several scenario rows together and choose **Run Selected Scenarios as One Batch**
to run them as one suite after the iterations prompt. **Run Scenarios...** and **Run
Selected Scenarios as One Batch** also work in Crew Sources, on a source's **Fitness
Scenarios**, against its deployment. Each batch is one CrewFitnessSuite, judged together,
with one XLSX, and the fitness dashboard opens on it. See
[Fitness from the editor](../fitness/).

Click any item for its live YAML in a read-only editor. The title bar has **Open Crews Overview**,, **Refresh Moots**, **Continue a Saved Conversation**, and
**Select Kubernetes Context**.

A crew's row has an **Ask** button, and its menu holds **Memory**, **Open Dashboard**, **Open Fitness
Dashboard**, **Show Live YAML**, **Show Bundle YAML** (the Crew with its Agents,
PromptModules, and Skills in one document), **Show Live YAML (raw)**, **Redeploy**, **Deploy a Git Revision**, **Run
Fitness**, **Follow Flux Rollout** (for Flux), and **Undeploy**. CrewForge finds a crew's
source among the workspace's crew sources: the one the Crew names, else the one that
renders a crew of its name. When none is open it says so. **Undeploy** works without a
source. A Flux-managed crew changes only through git.

### Crew Sources

The crews in your workspace: Helm charts whose templates declare a Kubemoot Crew, and
folders of plain manifests that include one (a bundle). Each source reads as its crew's
display name, with where it stands on its line: *not deployed*, *Deployed to Moot
crew-helpdesk*, or *Deployed to 2 Moots*. A source whose files differ from what runs adds
", edited" and a delta icon, and its tooltip says what differs. The chart version `0.0.0`
that git holds never counts as a difference. Inside a crew, agents and prompts show their short name (the
`kubemoot.ai/display-name` annotation, else the Kubernetes name without the `<crew>-`
prefix), and the tooltip keeps the full Kubernetes name.

Each source expands to what it declares, in the same groups as Moots: the Crew,
**Agents**, **Prompts**, **Skills**, **Models**, **RAG Sources**, **MCP Servers**,
**Tools**, **Policies**, **Notifications**, and **Fitness Scenarios**. Click an object to
open its file at that object. Something the source names but does not declare, such as
an MCP server the cluster provides, shows as *shared, installed elsewhere*, or as *not in
this source* when it should be there. After the groups come its deployments, one per
namespace. A source can be deployed to many namespaces.

To define more of the crew, use **Add &lt;Kind&gt;...** on a group (the **+** on its line):
**Add Agent...** (a form: the agent's name, what it does in plain words, how it takes part
as a tooler, analyst, or researcher, and an optional category label of your own; it writes the
agent's manifests into the source, with `kubectl kmoot agent add` when your kubectl kmoot has it),
**Add PromptModule...**
(ADL or prose, and its order), **Add Skill...**, **Add RAGSource...**,
**Add EmbeddingModel...**, **Add MCPServer...**, **Add CrewSchedulingPolicy...**, and
**Add NotificationSink...**. CrewForge writes the new object in the shape of the source's
own: in a chart, a file under `templates/` labeled with the crew (with the chart's
common-labels helper when it has one); in a bundle, a YAML file beside the Crew in its
namespace. The file opens, the object appears in the tree, and Lint checks it.

The Models group's action is **Edit Scheduling Needs...** (the gear on its line, also on
the Policies group). It states what the crew needs for one discussion phase, such as
triage or mulling, in the crew's **CrewSchedulingPolicy**, and names no model, so the
cluster's model catalog supplies the models and the crew stays portable:

- **Required abilities**: tool-calling, reasoning, or vision. Every model for the phase
  must have them (the rule's `require`).
- **Preferred size**: small (under 12B parameters), medium (12B up to 30B), or large (30B
  and over). A preference, not a requirement: a cluster without that size still runs the
  crew (a weighted `prefer` on `kubemoot.ai/size`).
- **preferFaster**: 0 to 100 points for the model the cluster measured faster; 0 turns it
  off.

Each question offers what the policy states now. CrewForge rewrites that phase's rule in
the file, or adds one, and keeps the rest of the file as it is. A comment on a line of its
own inside that rule moves above it; a comment at the end of one of its lines is not kept.
A size or speed preference replaces `qualityBias` for that phase. A crew with no policy is
offered **Add CrewSchedulingPolicy...** first. A chart whose rules a template writes, or
whose policy spec a Helm action wraps, is left to you.

**Add Crew-Local Model (Advanced)...**, in the Models group's menu, is for a crew that
must bring its own model. It warns first: a crew with Models of its own stops using the
cluster's model catalog and uses only those, on the servers they name. It writes the
Model's `parameters`, `capabilities`, and context length, with the `kubemoot.ai/size`
and `capability/<name>` labels the crew's rules match, and no `latencyClass`, which is
retired.

**Remove from Source...** on a declared object moves its file to the trash, or takes its
document out of a file that holds others, after a confirmation that names anything that
still refers to it. An object a template loop makes, such as a Model from `values.yaml`,
is refused: change the values instead. Nothing in the cluster changes until the next
deploy; the operator cleans up after a removed object.

Under each deployment:

- **Drift**: the Kubemoot objects whose spec differs from the source, missing ones, and
  extra ones. Click one for a diff between live and source. A Flux-managed deployment
  renders with its HelmRelease values and shows the release state.
- A **Fitness** node listing its fitness runs. See [Fitness from the editor](../fitness/).

The view follows the file system, so adding, renaming, or deleting a crew folder or one
of its files updates it by itself. **Refresh** stays on the title bar as a fallback. A
source whose render fails shows the error as an item.

The title bar has **Add Crew...** (the **+**) and **Refresh Crew Sources**. **Add Crew...**
opens one form page with two choices.

- **Create a new crew** asks for a display name and a Kubernetes name (it follows the
  display name until you edit it), and a folder with **Browse...** (the last folder you
  used, else the workspace root). The form shows the path it will create, scaffolds the crew
  with `kubectl kmoot crew init` (`kubectl kmoot create` on an older kubectl kmoot), adds it to the list, and opens
  its page. A new crew is one coordinator; add agents afterwards.
- **Add an existing crew** searches a folder and lists the crews found, each with its kind
  and its path inside the folder. The ones already listed show checked as "already added",
  and **Add 2 crews** (the count follows your ticks) adds the ones you tick.

Enter in a field presses the main button when the form is valid, Escape cancels, and
problems show on the page. **Remove from List** forgets a crew and keeps its files. The create choice needs a
current `kubectl kmoot` release. In the
Explorer, **New Kubemoot Crew Here** is on folders outside crew sources and **View in
CrewForge** is on files and folders inside one.

### One list of actions per object

Every kind of object that has both a row in a view and a page offers one list of actions:
a Moot, a crew, a crew source, an agent and the other objects of a crew, the memory of a
Moot or of a crew, and a crew's fitness. The right-click menu of the row and the page's
buttons plus **More** hold the same actions, under the same names, in the same order and
groups, and **More** draws a separator where the menu does. The primary actions are the
page's buttons. An action that does not apply is greyed on the page, with the reason as
text beside it, and hidden from the right-click menu, which cannot show a reason.

**Create Crew Here...** on a Moot opens a form titled "New crew in Moot X" that creates the
crew and then deploys it to that Moot.

For a Moot the list is **Ask**, **Create Crew Here...**, **Deploy a Crew Source Here...**,
**Edit...**, **Rename...**, **Memory**, **Export Memory...**, **Import Memory...**,
**Copy Moot Name**, **Sign In** and **Sign Out**, **Refresh** and **Delete...**. For a
memory it is **Export Memory...**, **Refresh**, **Add Fact...**, **Import Memory...** and
**Clear All Facts...**.

The commands behind these actions are `crewforge.renameMoot`, `crewforge.addMemoryFact`,
`crewforge.clearMemory` and `crewforge.refreshObject`. They appear in the menus and on the
pages, and are hidden from the Command Palette because each acts on a selected row.

### The Moot page

A Moot is a first-class kind. Its page shows its door, where people sign in, its crews,
conditions and events, its manifest on the Live tab, and the pods it runs on the Runtime tab.
CrewForge creates no other object: a Moot is made by **New Moot...**, and the operator makes
the space it owns. The YAML language server checks a Moot against the schema the cluster
serves, so a misspelled field is an error. A crew chart never renders a Moot: a Moot is
cluster scoped and named for its project, and a crew can only narrow who may ask it. The
access, identity, connected accounts, and network settings live on the Moot's `spec.door`,
and CrewForge does not offer them on a Crew.

A Moot's page and a crew's chat page each carry one line that says who CrewForge acts as at
that Moot's door:

- **Signed in as alice at idp.example.org**: the door signs people in at that provider and
  you have a sign-in.
- **Not signed in**: the door signs people in and you have none. **Sign In to a Crew Identity
  Provider...** on the Moot page, or **Sign in** in the chat, makes one.
- **Acting as your kubeconfig user dev-admin**: the door takes Kubernetes tokens, and the
  user is the one your current context names.
- **No token is sent: ...**: the Moot names a sign-in CrewForge cannot use, with the reason.
  CrewForge never falls back to your Kubernetes token there.

The line follows a change of context and any sign-in or sign-out, whether made here or in the
Accounts menu. It never shows a token or any part of one. For the sign-in flow, see
[Sign in to a Moot that checks who is asking](../settings-and-permissions/#sign-in-to-a-moot-that-checks-who-is-asking).

### Rename a Moot

Kubernetes cannot rename an object, so **Rename...** copies the Moot. It is offered on a
Moot with no crews; for a Moot with crews the page greys it with "Move or delete its crews
first" and the right-click menu hides it. The form opens with the current name selected and
checks the new name as you type against the
[Kubernetes naming rules](https://kubernetes.io/docs/concepts/overview/working-with-objects/names/#dns-label-names)
and against the Moots that exist. Then CrewForge:

1. creates a new Moot with the same spec (its door, access and every other setting) and the
   same labels and annotations, never merging into a Moot that appears under that name;
2. waits until the new Moot reports Ready, with the steps shown;
3. reads the old Moot once more, and stops if it gained crews or came under Flux;
4. deletes the old Moot and waits until it is gone;
5. selects the new Moot in the Moots view.

Moot memory is not carried over; it is deleted with the old Moot, as Delete does. Rename stays
off until you tick "I understand the old Moot's memory is deleted".

If a step fails, CrewForge stops and says what happened. It deletes the old Moot only after
the new one is Ready, and it offers to delete a new Moot left behind. A Moot that Flux applies
from git is refused: rename its manifest in git.

## Dashboards

Dashboards open as editor tabs with the Kubemoot mark. They read again every few seconds
while visible, and the fitness dashboard reads more often while a run is going. They are
read-only pages: they show data and can only ask the extension to run one of its own
buttons.

### Crews Overview

Open it from the dashboard icon on Moots, **CrewForge: Open Crews Overview**, or
the first item of Moots. It is a table of every deployed crew your kubeconfig
can see: name, namespace, phase and readiness, agents ready out of total, chart version,
channel (helm, bundle, flux), last deploy time, the turn answering now, recent problems,
and whether a local source is open. Click a crew for its dashboard. The header says what
CrewForge is connected to. The Kubernetes name sits beside the display name.

### Where the display name shows

A crew's display name is the name people read. It appears in the Moots and Crew
Sources labels, the crew dashboard's heading and tab title (with the Kubernetes name beside
where it runs), the fitness dashboard's tab (`<display name> fitness`) and heading, the
chat's tab title and heading (the Kubernetes name shows on hover and beside the namespace),
and the Crews Overview table. A crew without a display name shows its Kubernetes name.

### Crew dashboard

Click a crew in Crew Sources or Moots. The tab is titled with the crew's display
name.
Its buttons are **Deploy to a Moot...**, **Redeploy**, **Undeploy**, **Ask**, **Run
Fitness**, **Fitness Runs**, **Lint**, **Show YAML**, and **Refresh**. A button that does
not apply is disabled, with the reason in its tooltip. Five tabs sit under the buttons:
**Overview**, **Source**, **Live**, **Runtime**, and **Diff**. A Moot's page has Overview, Live,
and Runtime.

**Overview** shows:

- the crew's name and description;
- the **source**: path, chart name, chart version, and app version;
- the **deployment**: namespace and context, channel, Helm release, deployed chart and app
  version, first deploy and last redeploy, and what a CrewForge deploy recorded;
- the **contents**: how many objects each group holds, from the cluster when the crew is
  deployed, else from the source. Click a group to select it in the tree;
- the **agents**, counted by role, with the capabilities each declares and whether each is
  ready, followed by the Models the source declares;
- the Crew's **phase**, message, and status conditions, with whether it is reconciled, whether
  it **can answer** (and if not, why, as "waiting for an accelerator: ..."), its **capacity**,
  the generation Kubemoot observed out of the generation declared, and the last retention
  cleanup with any invalid retention setting;
- your **conversations** with it on this computer: conversations, turns, the turn
  answering now, and the newest problems saved with a turn;

A crew's state reads the way Kubemoot reports it. `Ready` means the crew is reconciled as
declared. A reconciled crew whose models are away shows `WaitingForCapacity` and a warning,
with the model catalog's reason ("waiting for an accelerator: ...") in its tooltip, its
dashboard, and the chat input. A crew answers only when it is reconciled, in phase `Ready`,
and its `CapacityAvailable` condition is True (on a Kubemoot without that condition, when it
is reconciled and `Ready`). For a crew that Flux manages, the Overview shows the
HelmRelease: ready, revision, last attempt, and drift.

The **Context cost** section shows what each agent's context costs, read from the Crew
status (`status.context` and `status.agents[].context`) and never computed by CrewForge: the
crew's total prompt and tool-definition characters, and per agent its prompt characters,
tool-definition characters, and tool count, and per model the last and average prompt tokens
the model server counted. An agent that has not reported shows "no report yet", never zero.

A banner says when the source's chart version differs from the deployed one.

![The crew dashboard's Overview tab for the helpdesk crew: source, deployment, a Contents line counting each group, agents, and live status sections.](../crew-overview.png)

**Source** lists the objects the local source renders, grouped by kind. Click one to open
its file at the object.

**Live** lists the crew's objects as the cluster holds them, normalized the same way as
Compare with Live. **Show Raw** shows everything the API server holds, status included. The
tab's **Format** dropdown chooses YAML, JSON, or KYAML, normalized or raw, and **Open in
Editor** opens a read-only document. `crewforge.yamlFormat` sets the default.

**Runtime** shows the pods as `kubectl get pods` shows them. Each pod opens to its
containers with their images and state, and a **Logs** button. The tab also shows usage and
events.

**Diff** lists each object that is changed, missing in the cluster, or extra in it, with
the normalized diff inline: lines marked `-` are live only and lines marked `+` are
source only. **Open in Diff Editor** opens the same comparison in VS Code's diff view.

![The Diff tab for the helpdesk crew: one of 15 objects differs, with the description line in red for live and green for source.](../crew-diff.png)

A tab whose side is missing says why and offers the way to it: **Open the Crew's Source
Folder...** when no source is open, **Deploy to a Moot...** when the crew is not
deployed, and **Select Kubernetes Context** when the cluster cannot be reached.

### Fitness dashboard

Click a **Fitness** node, a run, or **Open Fitness Dashboard**. The tab reads
`<display name> fitness` and the heading `Fitness: <display name>`. It shows the crew's runs and the selected one in detail, with
**Pause**, **Resume**, and **Stop**. A live crew that carries deployed scenarios can run
from here without a source. See
[Fitness from the editor](../fitness/).

### Where the numbers come from

The Kubernetes API supplies Crews, Agents, and every other Kubemoot object of a crew,
fitness runs and their iterations, the operator Deployment, the server version, and the
CRD schema. The MCP gateway's tool list, read through the Kubernetes service proxy,
supplies each tool's description and input schema. `helm status` supplies
release times. CrewForge's saved conversations supply the conversation counts. A suite's per-scenario
results and the judge's progress, scores, and reasons come from the CrewFitnessSuite status
(`status.scenarios`, `status.judge`), read through the Kubernetes API after the operator has
removed the iterations. CrewForge reads no Kubemoot dashboard API; with `crewforge.dashboardUrl`
set, the dashboard is a link for transcripts and the results workbook.

## Compare with Live, Show Source, and Show Live

Each deployment lists its objects with a state: in sync, changed in source, in source but
not deployed, or deployed but not in source. The diff is normalized so only what a person
wrote can differ. Both sides leave out `status`, the server's bookkeeping (managed
fields, resource version, uid, generation, creation timestamp, finalizers), the
annotations Helm, kubectl, and CrewForge add, and the labels releases stamp. Every map's
keys are sorted. When the source's chart version differs from the deployed one, a banner
says so, for example "source 0.2.2, deployed 0.46.0-rc.0".

To look at one side alone, use a resource's menu or the diff editor's title bar:

- **Show Source YAML**: the object as the source renders it, read-only, with a link that
  opens its source file at the object.
- **Show Live YAML**: the cluster's object, normalized the same way.
- **Show Live YAML (raw)**: everything the API server holds, status and all.

These views, and Compare with Live, write YAML as block YAML by default. Set
`crewforge.yamlFormat` to `kyaml` to write [KYAML](../settings-and-permissions/) instead:
every string quoted, maps in `{ }`, lists in `[ ]`. Both sides of a comparison use the
chosen form, and the result is still valid YAML.

With the Red Hat YAML extension installed, Kubemoot manifests are also checked against
your cluster's own schema as you type.

## The chat

Choose **Ask** on a crew. The chat opens beside the view, one panel per crew. A narrow
panel keeps messages readable, and the conversations list opens over the chat from the
menu button.

- **Sending.** The send button shows once there is text to send and the crew can take it.
  While the crew answers, **Stop** takes its place; Enter never stops a turn. When the
  crew is not ready, waiting for an accelerator, in an error state, or out of reach (the
  cluster, or its discussion gateway), sending waits and the reason shows above the input,
  such as "The crew is not ready: phase Pending" or "waiting for an accelerator: ..." with
  the model catalog's message.
- **Progress.** Each agent has a card while a turn runs. A card turns red when its agent
  failed or could not run.
- **Answers.** The crew's answer is rendered as Markdown, with its time and how long the
  crew took, for example `03:36 PM` and `42 s`.
- **Failures stay visible.** When the turn ends, anything that went wrong stays under the
  answer: an agent that failed, could not run, or had not finished, a gateway error, a
  timeout, or a stop. It is saved with the conversation.
- **Message actions.** Under each message, a row of buttons appears on hover or keyboard
  focus. For your question: **Copy**, **Ask again** (sends it as a new turn), and **Edit
  and resend** (puts it back in the input). For the crew's answer: **Copy** (its
  Markdown) and **Ask the question again**.
- **Conversations.** A conversation is named after its first question. The buttons in a
  chat's header **Rename** it, **Delete** it from this computer (after asking; the crew is
  not changed), copy the whole conversation as Markdown, and save it as Markdown.
  **CrewForge: Continue a Saved Conversation** reopens a saved one, and **CrewForge: Open
  Conversations Folder** shows where they are kept.
- **Stop, Pause, Resume and Delete from the crew.** Once the crew has answered, the chat
  header and each saved conversation in the list (on hover or keyboard focus) offer four
  buttons that act on the crew itself, through the same gateway connection and token as
  **Ask**. **Stop**, **Pause** and **Resume** control the conversation's running
  discussion; a conversation with nothing running is refused, and the chat says so. Which of
  them a menu offers comes from the crew's own state, read when the chat opens, every few
  seconds while a turn is queued, running, or paused, and after each action, so a
  conversation running elsewhere (the dashboard, `kubectl kmoot`) offers **Stop** and **Pause** too.
  A question that still waits in the crew's queue offers **Cancel** alone, and the chat says
  where it waits ("2 questions ahead"). **Stop** says what happened: stopped, cancelled (the
  question was still queued), nothing to stop, or a warning that the crew did not confirm and
  the work may still be running. A turn you stopped is saved as "Stopped by you. The crew did
  not answer this turn.", never as the crew's answer.
  **Delete from this computer...** in the header menu removes only the copy on your computer.
  **Delete from the crew** asks first, removes the conversation from every place the crew
  keeps it, and shows what it removed in each store and what it cannot remove (logs and
  backups). A conversation that is still running offers **Stop and delete**. A delete
  that could not clear every store says which; repeat it to remove what is left. The copy
  on your computer stays until you delete it from this computer. Acting on another
  caller's conversation needs the `kubemoot-conversation-controller` role and a reason;
  CrewForge asks for the reason when the gateway says it is needed. See
  [Settings and permissions](../settings-and-permissions/#acting-on-conversations).
- **Live updates.** An open chat listens to the crew's conversation events, once per
  crew. When a conversation has something new, such as a late answer, a scheduled
  reminder that fired, or a follow-up, CrewForge marks it in the list with a dot, reads
  the conversation again from your saved copy, and says so under the chat. The dot clears
  when you open the conversation or ask in it. A dropped connection reopens and continues
  after the last event received, so no news is lost or repeated. A crew sends events only
  for conversations you own. See
  [the event stream](../../../concepts/conversations-turns-and-threads/#hearing-that-a-conversation-has-something-new).
- **Export Conversation as Markdown.** With a chat panel open, run **CrewForge: Export
  Conversation as Markdown** from the Command Palette. A save dialog offers a file named
  for the crew and the conversation title, and the file holds the whole conversation as
  Markdown, the same text the chat header's save button writes. The command appears in the
  palette only while a chat panel has focus; run elsewhere it has nothing to export.
- **Ask about code.** Select code in an editor and choose **Ask a Crew about the
  Selection** from the editor's context menu. Pick a crew; its chat opens with the
  selection in the input, fenced and labelled with its file and language, ready for your
  question.
- **Powered by Kubemoot** opens the Kubemoot dashboard when `crewforge.dashboardUrl` is set.

## In the editor

- **Status bar, crew.** While a file of a crew source is open, an item names the crew and
  where it stands: not deployed, deployed in a namespace and in sync, or deployed and
  changed. Click it for the next steps.
- **Next Steps...** The menu behind the crew item in the status bar, also available as
  **CrewForge: Next Steps...** in the Command Palette. It lists what makes sense for the
  crew's state, so the next move is one pick away:

  | The crew is | The menu offers |
  |---|---|
  | Not deployed | Deploy to a Moot..., Lint, Change the Moot Redeploy Uses... |
  | Deployed, changed since deploy | Redeploy, Lint, Ask, Run Fitness, Change the Namespace Redeploy Uses... |
  | Deployed and in sync | Ask, Run Fitness, Show in the Moots view, Lint, Change the Moot Redeploy Uses... |
  | State unknown | Check the state again, Deploy to a Moot..., Lint, Change the Moot Redeploy Uses... |

  Each pick runs the same action as its button elsewhere. The command needs a crew
  source: with a file of a source open it acts on that crew, otherwise it asks which
  source.
- **Status bar, connection.** The context CrewForge uses. Click it to switch. See
  [Install and connect](../install-and-connect/#what-you-are-connected-to).
- **Code lens.** In an open crew manifest, a lens above the Crew offers **Ask in** each
  namespace it is deployed to, and every other Kubemoot object shows its drift state in
  each deployment where it was compared. Click one for the diff.
- **Problems panel.** Lint findings, on the file and line they concern.
- **Explorer.** **New Kubemoot Crew Here** and **View in CrewForge**.
- **Editor context menu.** **Ask a Crew about the Selection**.

## Crew memory

Every crew and every Moot has a **Memory** row in the Moots view. Right-click a deployed
crew or a Moot for **Memory**, **Export Memory...**, and **Import Memory...**. Right-click the
Memory row itself for **Export Memory...**, **Refresh**, **Add Fact...**, **Import Memory...**,
and **Clear All Facts...**, the same actions the page offers.

The page is an inspector of the facts: a count, a search over topic, key, text, and agent,
filters by topic and by the agent that added a fact, and the facts grouped by topic with
their text, the agent, and when (hover the time for the Moot thread it was learned in), with
**Copy**, **Edit**, and **Delete** on each. Entries the export left out (a fact that holds a
credential is never exported as memory) show as counts with the reason, never their text. A
Moot's page shows what all of its crews share. An empty memory says what memory is in a
sentence.

Changes go through the operator's report routes, the same ones `kubectl kmoot memory` uses, with
your own credentials:

- **Edit** opens a form with the fact's text, then asks you to confirm, naming the crew or
  the Moot. **Delete** confirms the same way.
- **Add Fact...** opens a form for a topic, a key, and the text. A fact whose topic or key
  the operator would refuse (anything but letters, digits, dots, hyphens, and underscores)
  can be copied but not changed here.
- **Clear All Facts...** asks you to type the name of the crew or the Moot on the page
  itself, beside a Clear button that stays off until it matches.
- **Export Memory...** saves the OMPI export as `<crew>-memory-ompi.zip`
  (`<moot>-moot-memory-ompi.zip` for a Moot's memory) in a folder you pick.
- **Import Memory...** picks an OMPI export zip, shows what it holds (facts, topics, and
  protocol version 0.6), asks you to confirm naming the crew or the Moot, sends it, and
  reports the facts added, merged, replaced, and refused. A zip that is not an OMPI export,
  or names another protocol version, sends nothing.

Each change needs `update` on the Crew (on the Moot for a Moot's memory) and the matching
`reports.kubemoot.ai` rights. When the cluster says your account lacks them, the buttons
stay grey with the reason on the page. See
[Settings and permissions](../settings-and-permissions/#reading-and-changing-memory) for how
CrewForge reaches the export, and
[`kubectl kmoot memory export`](../../../reference/kmoot/#kubectl-kmoot-memory) and
[Data ownership](../../../operating/data-ownership/) for the same export from the command
line.

## Action reference

| Action | When to use it | What it changes |
|---|---|---|
| **Add Crew...** (create) / **New Kubemoot Crew Here** | Start a new crew | A new chart folder on disk, written by `kubectl kmoot crew init` (`kubectl kmoot create --display-name ... --chart` on an older kubectl kmoot): the starter crew, a read-only guide to its namespace, with 1 to 5 specialists as you choose. Nothing on the cluster. |
| **Deploy to a Moot...** | Deploy a crew, here or to one more Moot | `helm upgrade --install` (a bundle: `kubectl apply --server-side`) into the namespace of the Moot you pick, which is the Moot's `status.namespace`. The Moots you may view are listed by name, with **New Moot...**, which opens the New Moot form (deploy again once the Moot is Ready). The last Moot is offered, and Redeploy then uses it. Records the source on the Crew and waits until it is ready. |
| **New Moot...** | Start a project for crews | One create of a cluster-scoped Moot, from a name and the try-out box (anyone who can reach the door may ask, on by default). **Edit Moot** changes the name pattern for its space and the sign-in. CrewForge creates no namespace: the operator makes it. |
| **Delete Moot...** | Remove a project | After a confirmation that names the Moot's crews and says its data and the namespace it created go with it (and offers **Export Memory First...**, which deletes nothing), one delete of the Moot. The operator's finalizer deletes the crews, their data and the namespace the Moot created or adopted (one it only used is kept). |
| **Redeploy** (on a source) | After editing a deployed crew | The same release in the Moot you last deployed to, upgraded from the source. Waits for the agents again. |
| **Redeploy** (on a deployment or a deployed crew) | A deployment is behind its source | That deployment, through the channel it came by. A bundle applies only the objects that differ. |
| **Deploy with a Channel...** | Pick the channel too, such as Flux | A Helm release or bundle in the namespace of a Moot you pick. For Flux, nothing: it tells you to commit and push. A Moot where Flux or a bundle already owns the crew is refused. |
| **Apply Only This Object (kubectl apply)** | One changed or missing object of a bundle | That one Kubemoot object. |
| **Deploy a Git Revision (Roll Back or Forward)** | Go back to, or forward to, a committed version | The deployment, rendered from that commit. Your working tree is not touched. |
| **Follow Flux Rollout (GitOps channel)** | A crew Flux manages, after you push | Nothing. It follows the HelmRelease until it settles. |
| **Undeploy** | Take a crew out of a Moot | `helm uninstall` of its release, or deletes the Kubemoot objects the bundle renders. The operator's finalizers clean up the rest. The Moot and its namespace stay: **Delete Moot...** removes the Moot, and with it a namespace the Moot created. |
| **Delete Source... (move folder to trash)** | Throw away a crew you no longer want | The source folder moves to your trash after a confirmation that names it. If the crew is deployed, it offers to undeploy first. A workspace folder, or a folder holding another crew source, is refused. The cluster does not change otherwise. |
| **Rename...** > **Change the Display Name** | Change the name people read | The `kubemoot.ai/display-name` annotation in the source (and `Chart.yaml` for a chart), and on each deployed copy right away, with no redeploy. A copy Flux deploys takes it from git: commit and push. |
| **Rename...** > **Change the Kubernetes Name...** | Give a crew a new Kubernetes name | The chart name, the Crew, every name built on the crew's (agents, PromptModules, policy, fitness suites) and the references to them, and the folder when it carries the crew's name. Other keys, prompt text, and `.tpl` helpers stay as they are. A deployed crew keeps its old name: redeploy to deploy the new one, and undeploy the old one. |
| **Compare Source with Live (normalized diff)** | See how a deployed object differs from its source | Nothing. |
| **Show Source YAML** / **Show Live YAML** / **Show Live YAML (raw)** | Look at one side alone | Nothing. |
| **Lint (helm lint and schema check)** | Before deploying, or any time | Nothing. Findings go to the Problems panel. |
| **Add &lt;Kind&gt;...** | Define another part of a crew: an Agent, a PromptModule, a RAG source, a scheduling policy, and so on | A new file in the source, opened in the editor and linted. Nothing on the cluster until you deploy. |
| **Edit Scheduling Needs...** | Say what models a phase needs: abilities, a preferred size, preferFaster | That phase's rule in the crew's CrewSchedulingPolicy file, opened at the rule and linted. Nothing on the cluster until you deploy. |
| **Add Crew-Local Model (Advanced)...** | Give a crew a model of its own, after a warning | A new Model file in the source. Once deployed, the crew uses only its own Models instead of the cluster's model catalog. |
| **Remove from Source...** | Take a part out of a crew's source | Its file moves to the trash, or its document leaves a file that holds others, after a confirmation. Nothing on the cluster until you deploy. |
| **Show Tool Details** | See where a tool comes from and what it takes | Nothing. A read-only page. |
| **Memory**, **Add Fact...**, **Clear All Facts...**, **Import Memory...** | Inspect or change what a crew or a Moot has learned | Facts through the operator's report routes, after a confirmation that names the crew or Moot. **Export Memory...** writes a zip to the folder you pick. |
| **Ask** | Try a deployed crew | Nothing on the cluster. The chat is a discussion turn. |
| **Run Fitness** | Measure a deployed crew | Creates a fitness run (a Kubemoot object) in the crew's namespace. On a live crew it runs the deployed scenarios when it carries any, else the source's definitions. |
| **Run All Deployed Scenarios** / **Run Scenarios...** / **Run Selected Scenarios as One Batch** | Measure a deployed crew's scenarios as one batch | One CrewFitnessSuite in the crew's namespace, named `<crew>-all-<timestamp>` or `<crew>-batch-<n>-<timestamp>`. |
| **Run This Scenario Only** | Try one scenario after changing a prompt | One fitness run of one scenario, one iteration, marked so its dashboard offers Stop. |
| **Add / Rename / Delete Fitness Scenario** | Grow or tidy a crew's scenarios | Local files in the fitness folder only. Delete moves a file to the trash after a confirmation. |
| **Pause** / **Resume** / **Stop** (fitness dashboard) | Hold or end a running suite | Sets `spec.suspend` or `spec.cancel` on the suite. See [Fitness from the editor](../fitness/). |
| **Next Steps...** | Unsure what comes next for a crew source | Nothing itself. It lists the actions that fit the crew's state, and runs the one you pick. |
| **Stop** / **Pause** / **Resume** (chat) | Hold or end a running discussion | Sends the control to the crew's discussion gateway. Nothing on the cluster's objects changes. |
| **Delete from the crew** (chat) | Erase a conversation, for example on an erasure request | The crew erases the conversation from every store that holds it, after a confirmation, and CrewForge shows the report. It cannot be undone. Your saved copy stays. |
| **Export Conversation as Markdown** | Keep or share a chat | A Markdown file at the place you choose. The conversation and the crew do not change. |
| **Open Dashboard** / **Open Crews Overview** / **Open Fitness Dashboard** | See a crew, every crew, or a crew's fitness at a glance | Nothing. |
| **Select Kubernetes Context** / **Select Kubeconfig File** / **Show Connection Info** | Choose or check the cluster | Nothing on the cluster. |

`helm`, `kubectl`, and `git` come from your PATH. CrewForge runs them with its kubeconfig
and context. Lint reads the Kubemoot schemas from the cluster's OpenAPI. Without a
reachable cluster it lints with `helm lint` and the render alone, and says the schema
check was skipped.
