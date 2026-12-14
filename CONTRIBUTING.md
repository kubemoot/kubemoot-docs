# Contributing

Kubemoot is an independent open-source project under the Apache License 2.0. Contributing, support, governance, the code of conduct, security reporting, and releases are documented in one place: the [Community section of kubemoot.org](https://kubemoot.org/docs/community/). Ask questions and share ideas in [GitHub Discussions](https://github.com/orgs/kubemoot/discussions). Write to moot@kubemoot.org for anything else. Use security@kubemoot.org only to report a vulnerability, privately.

## Sign your commits

Every commit carries a Developer Certificate of Origin sign-off. Add it with
`git commit -s`; the DCO check on each pull request enforces it. There is no CLA.

Release notes list only user-facing commits (breaking, `feat`, `fix`, `perf`). Add the trailer `Release-Notes: keep` to a commit of another kind that users should read about; see the release-actions README.

Documentation contributions (the prose under `content/` and its images) are under CC BY 4.0. Code contributions are under the Apache License 2.0.

## Verify before you push

`make verify` runs what CI's short gate runs: the brand copies, the script pinning test, the
recording tapes, the release rules, the site build and the nginx checks (they need the
`kubemoot` checkout beside this one for the component docs, and nginx with passwordless
sudo; without them the build and serve checks are skipped with a note). A pre-push hook runs
it for you; enable it once per clone with `pre-commit install --hook-type pre-push` (install
[pre-commit](https://pre-commit.com) with `pipx install pre-commit`). CI stays the authority.

## Contributing to the docs site

Documentation for each component lives in that component's repo. To change the
operator, agent runtime, reference, or kubectl kmoot pages, edit `docs/` in
[kubemoot/kubemoot](https://github.com/kubemoot/kubemoot). To change the site shell,
landing page, or cross-cutting chapters, including the Community section, edit this repo.

## Dependency updates

[Renovate](https://docs.renovatebot.com/) (Mend's hosted app) opens the pull requests that
keep dependencies and pinned versions current. Its configuration is `renovate.json`, which
extends the shared preset in `kubemoot/.github` (`default.json`). Dependabot version updates
are off; GitHub's Dependabot security alerts stay on.

- Renovate runs early on Mondays (US Eastern) and lists everything behind, pending or held
  in the "Dependency Dashboard" issue of the repository.
- Patch updates arrive as one grouped pull request per ecosystem, minor updates as another.
  Security fixes open at once, outside the schedule, with the `security` label.
- A pull request merges on its own only when it is a patch update or a security fix, its
  required checks pass, it touches nothing under `.github/workflows` or `.github/actions`,
  and no release sitting is under way (the organization variable `RELEASE_SITTING` is empty).
  Renovate's own auto-merge is off; a repository workflow turns on GitHub auto-merge.
- Minor updates wait for the maintainers' weekly pass. Major updates wait on the
  dashboard until a maintainer approves them there. Workflow-file updates take a maintainer's
  review and merge.
- Renovate pull requests are exempt from the sign-off check, as Dependabot's are; a
  maintainer reviews what they merge.
