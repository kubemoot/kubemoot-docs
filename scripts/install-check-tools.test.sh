#!/usr/bin/env bash
# Tests the verified download (scripts/install-lib.sh) and scripts/install-check-tools.sh: a
# download that matches its sha256 installs, from an archive or as a raw binary; a wrong sha256
# exits non-zero and installs nothing; a failed download fails and installs nothing; an unknown
# tool exits 2; a tool already at the pinned version is not downloaded again. Fixtures are
# file:// URLs and a stub curl, so nothing touches the network.
#   scripts/install-check-tools.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
# shellcheck source=scripts/install-lib.sh
. "$here/install-lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

printf '#!/bin/sh\necho "tool 1.2.3"\n' >"$work/tool"
tar -czf "$work/tool.tar.gz" -C "$work" tool
good="$(sha256sum "$work/tool.tar.gz" | cut -d' ' -f1)"
raw="$(sha256sum "$work/tool" | cut -d' ' -f1)"
wrong="$(printf '0%.0s' {1..64})"

expect_status "an archive with the right sha256 installs" 0 install_verified "file://$work/tool.tar.gz" "$good" tool "$work/bin1/tool"
expect_status "the installed tool is executable" 0 test -x "$work/bin1/tool"
expect_status "a raw binary with the right sha256 installs" 0 install_verified "file://$work/tool" "$raw" "" "$work/bin2/tool"
expect_status "a wrong sha256 fails" 1 install_verified "file://$work/tool.tar.gz" "$wrong" tool "$work/bin3/tool"
expect_status "a wrong sha256 installs nothing" 1 test -e "$work/bin3/tool"
expect_status "a missing download fails" 1 install_verified "file://$work/absent.tar.gz" "$good" tool "$work/bin4/tool"
expect_status "a missing download installs nothing" 1 test -e "$work/bin4/tool"
expect_status "a member that is not in the archive fails" 1 install_verified "file://$work/tool.tar.gz" "$good" other "$work/bin5/tool"

installer="$here/install-check-tools.sh"
expect_status "an unknown tool exits 2" 2 "$installer" "$work/bin6" nonesuch
expect_status "no BIN_DIR is an error" 1 "$installer"

# A stub curl that always fails: a download attempt fails the installer, a skipped one does not.
mkdir -p "$work/stub"
printf '#!/bin/sh\necho "curl called" >&2\nexit 22\n' >"$work/stub/curl"
chmod +x "$work/stub/curl"
expect_status "a failed download fails the installer" 1 env PATH="$work/stub:$PATH" "$installer" "$work/bin7" vale
expect_status "a failed download installs nothing" 1 test -e "$work/bin7/vale"
mkdir -p "$work/bin8"
printf '#!/bin/sh\necho "vale version 3.31.0"\n' >"$work/bin8/vale"
chmod +x "$work/bin8/vale"
expect_status "a tool at the pinned version is not downloaded" 0 env PATH="$work/stub:$PATH" "$installer" "$work/bin8" vale
printf '#!/bin/sh\necho "vale version 0.0.1"\n' >"$work/bin8/vale"
expect_status "a tool at another version is downloaded again" 1 env PATH="$work/stub:$PATH" "$installer" "$work/bin8" vale

finish
