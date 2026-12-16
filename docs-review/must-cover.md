# Docs to cover before the docs publish

The steward owns this list and updates it with the sprint note each sprint. Each item has a title and one sentence on what the
documentation must say. The docs review sends the list with the pages and asks, for each item,
whether the pages cover it (with the page and a quote), cover it partly (with what is missing),
or do not mention it. The review checks presence and plain wording, never accuracy.

Format: one `- **Title.** Sentence.` line per item.

- **Who a crew is to its tools.** Kubernetes issues each crew a short-lived ServiceAccount token that the tool gateway only verifies, the agents of a crew share it, no component stores a long-lived token, and tool authorization needs a CNI that enforces NetworkPolicy.
- **What a Moot's budget counts.** Placed calls are checked before and counted after, fallback calls are counted after only, embedding calls are not counted, the limit is soft, and an unset budget means unmetered.
- **What install needs.** Install needs Docker, kubectl and a model server, fetches pinned and checksum-checked helm and kind on demand, and the KUBEMOOT_HELM and KUBEMOOT_KIND overrides and a dry run are described.
- **The CLI is kubectl kmoot.** Every page and example says `kubectl kmoot`, and the CLI comes from the kubemoot/kmoot repository.
- **Bringing in help.** A crew can bring in a seat, an independent sub-crew or a peer, the context dial sets how much a brief carries, recruits sleep and wake on a follow-up, only a person promotes one, and the Recruitment request needs an approval.
- **Crews ask crews as peers.** Peer calls go through the door, are off by default, allow listed pairs only, keep the same conversation and person, and default to depth 2 and four calls per thread.
- **The docs' own checks.** The Vale rules block generated-sounding prose and sentences that open with "There is", the Google and Microsoft rules are warnings, the public READMEs are checked, and the docs review crew is an advisory read before the docs publish.
