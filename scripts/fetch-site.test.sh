#!/usr/bin/env bash
# Tests scripts/fetch-site.sh against a local stub site: the pages of the sitemap land under the
# directory as served, a sitemap that lists a missing page is an error, and so is a missing sitemap.
#   scripts/fetch-site.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'stop_stubs; rm -rf "$work"' EXIT

mkdir -p "$work/site/docs/a" "$work/empty"
echo "<h1>home</h1>" >"$work/site/index.html"
echo "<h1>a</h1>" >"$work/site/docs/a/index.html"
printf '<urlset><url><loc>https://kubemoot.org/</loc></url><url><loc>https://kubemoot.org/docs/a/</loc></url></urlset>' >"$work/site/sitemap.xml"
site_url="" empty_url=""
serve_dir "$work/site" site_url
serve_dir "$work/empty" empty_url

expect_status "the pages of the sitemap are downloaded" 0 "$here/fetch-site.sh" "$site_url" "$work/out"
expect_status "the home page is as served" 0 grep -q "<h1>home</h1>" "$work/out/index.html"
expect_status "a nested page is as served" 0 grep -q "<h1>a</h1>" "$work/out/docs/a/index.html"
printf '<urlset><url><loc>https://kubemoot.org/docs/gone/</loc></url></urlset>' >"$work/site/sitemap.xml"
expect_status "a page the sitemap lists but the site lacks is an error" 2 "$here/fetch-site.sh" "$site_url" "$work/out2"
expect_status "a missing sitemap is an error" 2 "$here/fetch-site.sh" "$empty_url" "$work/out3"

finish
