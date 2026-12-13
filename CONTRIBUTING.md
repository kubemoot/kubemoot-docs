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
operator, agent runtime, reference, or kmctl pages, edit `docs/` in
[kubemoot/kubemoot](https://github.com/kubemoot/kubemoot). To change the site shell,
landing page, or cross-cutting chapters, including the Community section, edit this repo.
