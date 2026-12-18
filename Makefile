# The one local command: `make verify` runs what CI's short gate runs (ci-docs.yaml calls
# these same targets), so local and CI cannot drift. The pre-push hook
# (.pre-commit-config.yaml) calls it too.
#
#   verify-checks  brand copies, the script pinning test, the release rules, the recording tapes,
#                  the writing style (Vale), public safety (patterns and gitleaks), Markdown lint and spelling
#                  and the fixture tests of the Staging checks (licenses, headers, third-party loads, the command extractor) and of the badge download (the badge render test needs Hugo and runs in build-site); the checks
#                  themselves run in the Staging workflow against the repository and the preview
#   build-site     the Hugo build, the check that it rendered, and the checks of the built pages against the
#                  security headers, the vendored scripts and the third-party hosts (the build-site action calls it)
#   verify-links   the offline link and anchor check over the built site (scripts/check-links.sh)
#   verify-serve   nginx serves the built site with the image's nginx.conf (needs nginx; a
#                  developer host without passwordless sudo for nginx skips it)
# hugo.toml mounts the component docs from ../kubemoot/docs; without that checkout beside this
# one `make build-site` fails and a developer's `make verify` skips the build and the serve
# checks; in CI (CI is set) the serve checks fail rather than skip.
SITE_URL ?= https://kubemoot.org/
# The commit the site is built from; the build stamps it into /docs/build-sha.txt, which
# scripts/wait-for-preview.sh reads to know which candidate a served site is.
SITE_SHA ?= $(shell git rev-parse HEAD 2>/dev/null)
TAPE_BIN ?= $(CURDIR)/.tools/bin
# The shared release-actions checks, at the commit pinned in tapes/tool-versions.
RELEASE_ACTIONS_DIR ?= $(CURDIR)/.tools/release-actions
# The pinned Hugo (.hugo-version) is installed into .tools/bin by scripts/install-hugo.sh and found first.
export PATH := $(CURDIR)/.tools/bin:$(PATH)

.PHONY: verify verify-checks build-site verify-links verify-serve

# verify runs its steps in order (verify-serve reads the built public/), and a bare `make` keeps
# running the recordings target as before.
.NOTPARALLEL:
.DEFAULT_GOAL := recordings

verify: verify-checks
	@if [ -d ../kubemoot/docs ]; then $(MAKE) build-site && $(MAKE) verify-links && $(MAKE) verify-serve; \
	else echo "verify: ../kubemoot/docs not found, skipping the site build and the serve checks"; fi

verify-checks:
	scripts/brand-sync.sh check && scripts/brand-sync.test.sh
	scripts/check-site.test.sh
	scripts/check-go-mod.test.sh && scripts/check-go-mod.sh
	scripts/install-tape-tools.sh "$(TAPE_BIN)"
	PATH="$(TAPE_BIN):$$PATH" scripts/check-tapes.sh --validate
	scripts/release.test.sh
	scripts/install-check-tools.test.sh
	scripts/check-style.test.sh && scripts/check-style.sh content README.md
	scripts/docs-review/select-pages.test.sh && scripts/docs-review/review.test.sh
	scripts/check-docs-review-policy.test.sh && scripts/check-docs-review-policy.sh
	scripts/install-release-actions.test.sh
	scripts/install-release-actions.sh "$(RELEASE_ACTIONS_DIR)"
	scripts/install-check-tools.sh "$(TAPE_BIN)" gitleaks
	RELEASE_ACTIONS_DIR="$(RELEASE_ACTIONS_DIR)" GITLEAKS_BIN="$(TAPE_BIN)/gitleaks" scripts/check-public-safety.test.sh
	GITLEAKS_BIN="$(TAPE_BIN)/gitleaks" PRIVATE_ADDRESSES=true bash "$(RELEASE_ACTIONS_DIR)/public-safety/public-safety.sh"
	scripts/check-npm-licenses.test.sh && scripts/check-asset-licenses.test.sh && scripts/check-reuse.test.sh
	scripts/check-headers.test.sh && scripts/check-headers-source.test.sh && scripts/check-vendored-scripts.test.sh && scripts/check-third-party.test.sh && scripts/fetch-badges.test.sh && scripts/fetch-site.test.sh && scripts/install-chrome.test.sh
	npm ci && scripts/sass-wrapper.test.sh && scripts/check-markdown.test.sh && scripts/check-markdown.sh

build-site:
	scripts/install-hugo.test.sh && scripts/check-hugo-version.sh
	npm ci
	@# No `hugo mod get`: it upgrades Docsy past the go.mod pin; the build downloads the pinned
	@# module versions itself.
	@# The two OpenSSF badges are downloaded into assets/badges/ before Hugo reads them; a service that
	@# cannot be reached leaves a text link and a warning, never a failed build.
	scripts/fetch-badges.sh
	PATH="$(CURDIR)/scripts/bin:$$PATH" hugo --gc --minify --baseURL "$(SITE_URL)"
	@pages=$$(find public -name index.html | wc -l); echo "pages=$$pages"; \
	test -f public/index.html && test -f public/docs/index.html \
	  && test -f public/docs/introduction/quickstart/index.html \
	  && [ "$$pages" -ge 60 ] \
	  || { echo "the site did not render ($$pages pages); the component docs mount is probably empty" >&2; exit 1; }
	@test -n "$(SITE_SHA)" || { echo "build-site: no commit to stamp (not a git checkout and no SITE_SHA)" >&2; exit 1; }
	@echo "$(SITE_SHA)" > public/docs/build-sha.txt
	@# The build fails when a page needs more than the Content-Security-Policy allows (an inline script,
	@# style or handler), when the two header files differ, when a vendored script differs from its
	@# pin, or when a page loads from a third-party host.
	scripts/check-headers-source.sh public && scripts/check-vendored-scripts.sh public && scripts/check-third-party.sh public && scripts/check-mount-exclusions.test.sh && scripts/check-mount-exclusions.sh public && scripts/badge-render.test.sh

verify-links:
	scripts/check-links.test.sh && scripts/wait-for-preview.test.sh && scripts/resolve-preview-candidate.test.sh \
	  && scripts/fetch-candidate.test.sh && scripts/check-workflow-outputs.test.sh && scripts/check-preview-env.test.sh && scripts/check-links.sh public

verify-serve:
	@if [ "$$(id -u)" -eq 0 ] || sudo -n true 2>/dev/null || [ -n "$$NGINX_BIN" ]; then \
	  command -v "$${NGINX_BIN:-nginx}" >/dev/null || { echo "verify-serve: nginx not installed" >&2; exit 1; }; \
	  scripts/check-nginx.test.sh && scripts/check-nginx.sh public nginx.conf; \
	elif [ -n "$$CI" ]; then echo "verify-serve: nginx with passwordless sudo is required in CI" >&2; exit 1; \
	else echo "verify-serve: skipped (needs nginx with passwordless sudo, or NGINX_BIN)"; fi

# Terminal recordings: VHS renders each tape in tapes/ to GIF and WebM under
# static/recordings/. Needs vhs (https://github.com/charmbracelet/vhs), ttyd and ffmpeg.
TAPES := $(wildcard tapes/*.tape)
RECORDINGS := $(filter-out tapes/settings.tape,$(TAPES))

.PHONY: recordings validate-tapes check-tools

# The pinned tool versions are in tapes/tool-versions; scripts/install-tape-tools.sh
# installs vhs and ttyd from their release tags with a checksum check.
# Records against the cluster your kubectl points at. The quickstart tape also
# needs KUBEMOOT_CHECKOUT, the path of a kubemoot checkout at the latest release.
recordings: check-tools
	@mkdir -p static/recordings
	@for t in $(RECORDINGS); do echo "vhs $$t"; vhs "$$t" || exit 1; done

# Fails when vhs, ttyd or ffmpeg differ from tapes/tool-versions.
check-tools:
	@scripts/check-tapes.sh --tools

# Checks vhs and ttyd, then parses every tape without running it.
validate-tapes:
	@scripts/check-tapes.sh --validate
